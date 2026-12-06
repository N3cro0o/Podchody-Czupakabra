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
var curr_status := NETWORKING_MODE.NOT_CONNECTED

signal server_started(String)
signal client_connected(String, int)

signal debug_print_text(String)

func _ready() -> void:
	Noray.on_connect_nat.connect(handle_connect)
	Noray.on_connect_relay.connect(handle_connect)
	server_started.connect(server_init_extra)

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

func noray_connect_to_host(oid: String) -> Error:
	var err := await noray_register_connection()
	if err != OK:
		return err
	err = Noray.connect_nat(oid)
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
	var err = await PacketHandshake.over_enet(game_peer.host, address, port)
	if err != OK:
		push_error("Handshale failed: %s" % err)
		return err
	print("Handshake ok")
	print(multiplayer.get_peers())
	return OK
	
func handle_client_connect(address: String, port: int) -> Error:
	print("Server data: %s:%s" % [address, port])
	var udp = PacketPeerUDP.new()
	udp.bind(Noray.local_port)
	udp.set_dest_address(address, port)
	var err = await PacketHandshake.over_packet_peer(udp)
	udp.close()
	print("UDP closed")
	if err != OK:
		push_error("Handshake failed: %s" % err)
		return err
	var game_peer = ENetMultiplayerPeer.new()
	err = game_peer.create_client(address, port, 0, 0, 0, Noray.local_port)
	multiplayer.multiplayer_peer = game_peer
	if err != OK:
		push_error("Cannot connect to server: %s" % err)
		return err
	print("Client connected")
	client_connected.emit(address, port)
	return OK

func peer_connected(net_id: int) -> void:
	print("Peer ID: %d" % net_id)

func send_debug_text_rpc(text: String) -> void:
	rpc("rpc_print_debug_text", text)

#region RPC

@rpc("call_local")
func rpc_print_debug_text(text: String) -> void:
	print(text)
	debug_print_text.emit(text)

#endregion
