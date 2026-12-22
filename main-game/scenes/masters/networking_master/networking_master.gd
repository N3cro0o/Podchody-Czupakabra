class_name NetworkingMaster extends Node

enum NETWORKING_MODE {
	NOT_CONNECTED,
	CONNECTED,
	HOSTING,
	JOINING,
	JOINED,
}

@export var noray_host := "tomfol.io"
@export var noray_connection_port := 8890

var lobby_oid: String
var peers_connected: Dictionary[int, Gm.PLAYER_TYPE] = {1: Gm.PLAYER_TYPE.SPECTATOR}
var peers_connected_types: Array[int] = []
var peers_connected_status: Dictionary[int, bool] = {1: false}
var curr_status := NETWORKING_MODE.NOT_CONNECTED
var used_relay := false

var hunter_leader_id
var runaway_leader_id

signal server_started(String)
signal client_connected(String, int)
signal disconnected

signal debug_print_text(text: String)
signal player_lobby_information_recieved(dict: Dictionary, status: Dictionary)
signal network_hint_recieved(hint)
signal network_hunter_location_recieved(vec: Vector2)

func _ready() -> void:
	Noray.on_connect_nat.connect(handle_connect)
	Noray.on_connect_relay.connect(handle_connect)
	server_started.connect(server_init_extra)
	network_hint_recieved.connect(Gm.on_network_hint_recieved)
	Gm.ended_hint.connect(func(): rpc("recieve_hint_done"))

func _exit_tree() -> void:
	disconnect_from_host()

func disconnect_from_host(force := true):
	if multiplayer.multiplayer_peer != null:
		if !multiplayer.is_server() && force:
			rpc_id(1, "disconnect_peer", multiplayer.get_unique_id())
		elif force:
			rpc("disconnect_remote")
			multiplayer.multiplayer_peer.refuse_new_connections = true
			await get_tree().create_timer(1).timeout
			multiplayer.multiplayer_peer.refuse_new_connections = false
		multiplayer.peer_connected.disconnect(peer_connected)
		multiplayer.peer_disconnected.disconnect(peer_disconnected)
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
		disconnected.emit()

func noray_register_connection() -> Error:
	var err := OK
	err = await Noray.connect_to_host(noray_host, noray_connection_port)
	if err != OK:
		push_error("Fuck me noray is dead: %s" % err)
		return err
	Noray.register_host()
	await Noray.on_pid
	print("Noray gameid: ", Noray.oid)
	lobby_oid = Noray.oid
	err = await Noray.register_remote()
	if err != OK:
		push_error("Noray doesn't like me: %s" % err)
		return err
	curr_status = NETWORKING_MODE.CONNECTED
	return err

func noray_server_init() -> Error:
	print("Start server")
	if curr_status == NETWORKING_MODE.NOT_CONNECTED:
		await noray_register_connection()
	var peer := ENetMultiplayerPeer.new()
	var err = peer.create_server(Noray.local_port)
	multiplayer.multiplayer_peer = peer
	if err != OK:
		push_error("Cannot start game server: %s" % err)
		return err
	server_started.emit(lobby_oid)
	curr_status = NETWORKING_MODE.HOSTING
	return OK

func server_init_extra(_oid: String) -> void:
	multiplayer.peer_connected.connect(peer_connected)
	multiplayer.peer_disconnected.connect(peer_disconnected)
	Gm.player_type = Gm.PLAYER_TYPE.RUNAWAY_LEADER
	peers_connected_types = [0, 0, 0, 0, 1]
	peers_connected = {1: Gm.PLAYER_TYPE.SPECTATOR}
	peers_connected_status = {1: false}
	DisplayServer.clipboard_set(Noray.oid)

func noray_connect_to_host(oid: String) -> Error:
	var err := OK
	used_relay = false
	if curr_status == NETWORKING_MODE.NOT_CONNECTED:
		err = await noray_register_connection()
	if err != OK:
		return err
	curr_status = NETWORKING_MODE.JOINING
	print("Starting NAT")
	lobby_oid = oid
	err = Noray.connect_nat(lobby_oid)
	if err != OK:
		print("Error while starting NAT: ", err)
		err = relay_fallback()
		if err != OK:
			return err
	return OK

func handle_connect(address: String, port: int) -> Error:
	if curr_status == NETWORKING_MODE.HOSTING:
		return await handle_host_connect(address, port)
	else:
		return await handle_client_connect(address, port)

func handle_host_connect(address: String, port: int) -> Error:
	print("Client connected data: %s:%s" % [address, port])
	var game_peer = multiplayer.multiplayer_peer
	var err = await PacketHandshake.over_enet(game_peer.host, address, port, 60.0)
	if err != OK:
		push_error("Handshale failed: %s" % err)
		return err
	print("Handshake ok")
	return OK
	
func handle_client_connect(address: String, port: int) -> Error:
	print("Server data: %s:%s" % [address, port])
	print("Client local port: %s" % [Noray.local_port])
	var udp = PacketPeerUDP.new()
	var err := udp.bind(Noray.local_port)
	if err != OK:
		push_error("UDP bind died: %s" % err)
		print("UDP bind died: %s" % err)
		return err
	err = udp.set_dest_address(address, port)
	if err != OK:
		push_error("UDP address is gone...: %s" % err)
		print("UDP address is gone...: %s" % err)
		return err
	err = await PacketHandshake.over_packet_peer(udp, 60.0)
	udp.close()
	print("UDP closed")
	if err != OK:
		push_error("Handshake failed: %s" % err)
		if !used_relay:
			return relay_fallback()
		return err
	var game_peer = ENetMultiplayerPeer.new()
	err = game_peer.create_client(address, port, 0, 0, 0, Noray.local_port)
	multiplayer.multiplayer_peer = game_peer
	if err != OK:
		push_error("Cannot connect to server: %s" % err)
		return err
	print("Client connected")
	curr_status = NETWORKING_MODE.JOINED
	client_connected.emit(address, port)
	return OK

func client_toggle_ready() -> void:
	Gm.player_ready = !Gm.player_ready
	rpc_id(1, "toggle_player_ready", multiplayer.get_unique_id(), Gm.player_ready)

func relay_fallback() -> Error:
	if used_relay:
		return ERR_ALREADY_IN_USE
	used_relay = true
	print("Starting Relay")
	var err := Noray.connect_relay(lobby_oid)
	if err != OK:
		print("Error while starting Relay: ", err)
		return err
	return OK

func peer_connected(net_id: int) -> void:
	print("Peer ID connected: %d" % net_id)
	var new_role = get_rarest_role()
	peers_connected[net_id] = new_role
	peers_connected_types[new_role] += 1
	peers_connected_status[net_id] = false
	rpc_id(net_id, "get_player_role", new_role)
	rpc("get_player_lobby_ids", peers_connected, peers_connected_status)

func peer_disconnected(net_id: int) -> void:
	print("Peer ID disconnected: %d" % net_id)
	peers_connected_types[peers_connected[net_id]] -= 1
	peers_connected.erase(net_id)
	peers_connected_status.erase(net_id)
	rpc("get_player_lobby_ids", peers_connected, peers_connected_status)

func send_debug_text_rpc(text: String) -> void:
	rpc("rpc_print_debug_text", text)

func get_rarest_role() -> Gm.PLAYER_TYPE:
	# Check leaders
	if peers_connected_types[Gm.PLAYER_TYPE.RUNAWAY_LEADER] == 0:
		return Gm.PLAYER_TYPE.RUNAWAY_LEADER
	elif peers_connected_types[Gm.PLAYER_TYPE.HUNTER_LEADER] == 0:
		return Gm.PLAYER_TYPE.HUNTER_LEADER
	# Check plebs
	var runaway = peers_connected_types[Gm.PLAYER_TYPE.RUNAWAY]
	var huntr = peers_connected_types[Gm.PLAYER_TYPE.HUNTER]
	if runaway <= huntr:
		return Gm.PLAYER_TYPE.RUNAWAY
	else:
		return Gm.PLAYER_TYPE.HUNTER

func check_players_for_lobby() -> bool:
	var runaway = peers_connected_types[Gm.PLAYER_TYPE.RUNAWAY] + peers_connected_types[Gm.PLAYER_TYPE.RUNAWAY_LEADER]
	var huntr = peers_connected_types[Gm.PLAYER_TYPE.HUNTER] + peers_connected_types[Gm.PLAYER_TYPE.HUNTER_LEADER]
	return (huntr > 0) && (runaway > 0)

func check_start_game() -> void:
	var check := true
	var skip_first := true
	for stat in peers_connected_status:
		if skip_first:
			skip_first = false
			continue
		if !stat:
			check = false
			break
	if check:
		start_game()
	else:
		print("Not enough players")

func start_game():
	rpc("started_game")

func send_hint(hint: Gm.HintProperties):
	if Gm.player_type != Gm.PLAYER_TYPE.RUNAWAY && Gm.player_type != Gm.PLAYER_TYPE.RUNAWAY_LEADER:
		return
	var hint_json = JSON.stringify(hint.to_dictionary())
	rpc("recieve_hint", hint_json)

func send_hunter_location(vec: Vector2) -> void:
	rpc("recieve_hunter_location", vec)

#region RPC

@rpc("any_peer", "call_local")
func rpc_print_debug_text(text: String) -> void:
	print(text)
	debug_print_text.emit(text)

@rpc("call_local")
func get_player_lobby_ids(ids: Dictionary, status: Dictionary) -> void:
	player_lobby_information_recieved.emit(ids, status)

@rpc()
func get_player_role(new_role: Gm.PLAYER_TYPE) -> void:
	Gm.player_type = new_role

@rpc
func disconnect_remote() -> void:
	curr_status = NETWORKING_MODE.CONNECTED
	disconnect_from_host(false)

@rpc("authority")
func disconnect_peer(peer_id: int) -> void:
	multiplayer.multiplayer_peer.disconnect_peer(peer_id)

@rpc("any_peer")
func toggle_player_ready(peer_id: int, status: bool) -> void:
	peers_connected_status[peer_id] = status
	print("Client %d status: %s" % [peer_id, peers_connected_status[peer_id]])
	rpc("get_player_lobby_ids", peers_connected, peers_connected_status)
	var check := true
	var skip_first := true
	for stat in peers_connected_status:
		if skip_first:
			skip_first = false
			continue
		if !stat:
			check = false
			break
	if check:
		get_tree().create_timer(5).timeout.connect(check_start_game)

@rpc("authority", "call_local")
func started_game():
	Gm.change_scene("camera_game")

@rpc("any_peer", "call_local")
func recieve_hint(hint_json):
	var json = JSON.new()
	var err = json.parse(hint_json)
	if err != OK:
		push_error("Invalid json " + json.get_error_message() + " in " + str(json.get_error_line()))
		return
	var hint = json.data
	network_hint_recieved.emit(Gm.HintProperties.from_dictionary(hint))

@rpc("any_peer", "call_local")
func recieve_hint_done():
	print("Hunters finished hint")

@rpc("any_peer", "call_local")
func recieve_hunter_location(vec: Vector2):
	network_hunter_location_recieved.emit(vec)

#endregion
