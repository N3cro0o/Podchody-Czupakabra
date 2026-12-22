class_name LobbyMenu extends Control

const STATUS_STRING := "Current status: %s"

@onready var oid_edit: LineEdit = $Margin/VOuter/TextEdit
@onready var status: Label = $Margin/VOuter/Status
@onready var errors_label: Label = $Margin/VOuter/Errors
@onready var host_button: Button = $Margin/VOuter/LobbyButtons/Host
@onready var disconnect_button: Button = $Margin/VOuter/LobbyButtons/Disconnect
@onready var connect_button: Button = $Margin/VOuter/LobbyButtons/Connect
@onready var runaways_lobby_label: Label = $Margin/VOuter/LobbyBox/Runaways
@onready var hunters_lobby_label: Label = $Margin/VOuter/LobbyBox/Hunters
@onready var start_game_button: Button = $Margin/VOuter/StartGame

@onready var send_hello_world: Button = $Margin/VOuter/SendHelloWorld

func _ready() -> void:
	Nm.player_lobby_information_recieved.connect(update_lobby_label)
	Nm.disconnected.connect(disconnected)
	if Nm.curr_status == Nm.NETWORKING_MODE.HOSTING:
		setup_server(Noray.oid)

func _process(_delta: float) -> void:
	status.text = STATUS_STRING % Nm.NETWORKING_MODE.keys()[Nm.curr_status]

func setup_server(oid: String) -> void:
	oid_edit.text = oid
	oid_edit.editable = false
	connect_button.disabled = true
	host_button.visible = false
	disconnect_button.visible = true
	update_lobby_label(Nm.peers_connected, Nm.peers_connected_status)

func client_connected(_addr: String, _port: int) -> void:
	host_button.visible = false
	disconnect_button.visible = true
	start_game_button.visible = true

func disconnected() -> void:
	host_button.visible = true
	disconnect_button.visible = false
	connect_button.disabled = false
	oid_edit.editable = true
	oid_edit.text = ""
	start_game_button.visible = false
	# Signals
	if Nm.server_started.is_connected(setup_server):
		Nm.server_started.disconnect(setup_server)
	if Nm.client_connected.is_connected(client_connected):
		Nm.client_connected.disconnect(client_connected)

func update_lobby_label(ids: Dictionary, status_dict: Dictionary) -> void:
	runaways_lobby_label.text = "Runaways:"
	hunters_lobby_label.text = "Hunters:"
	for id in ids:
		var player_type = ids[id]
		var player_status = status_dict[id]
		if player_type == Gm.PLAYER_TYPE.HUNTER || player_type == Gm.PLAYER_TYPE.HUNTER_LEADER:
			hunters_lobby_label.text += "\n%s (%s)" % [str(id), player_status]
		elif player_type == Gm.PLAYER_TYPE.RUNAWAY || player_type == Gm.PLAYER_TYPE.RUNAWAY_LEADER:
			runaways_lobby_label.text += "\n%s (%s)" % [str(id), player_status]

func _on_host_pressed() -> void:
	Nm.server_started.connect(setup_server)
	Nm.noray_server_init()

func _on_connect_pressed() -> void:
	Nm.client_connected.connect(client_connected)
	Nm.noray_connect_to_host(oid_edit.text)

func _on_send_hello_world_pressed() -> void:
	Nm.send_debug_text_rpc("JEBAC NIKODEM SENIOR")

func _on_disconnect_pressed() -> void:
	Nm.disconnect_from_host()

func _on_start_game_pressed() -> void:
	#print("Pressed start button")
	#if !Gm.debug_mode:
		#if !multiplayer.is_server():
			#var str_err = "IDK how but you are not server"
			#push_error(str_err)
			#errors_label.text = str_err
			#return
		#if !Nm.check_players_for_lobby():
			#var str_err = "One Hunter and one Runaway needed to start"
			#push_error(str_err)
			#errors_label.text = str_err
			#return
	# Start gamingo, rad!
	# TODO send message to peers to start game
	#Nm.start_game()
	Nm.client_toggle_ready()
	print("Client ready status: %s" % Gm.player_ready)

func _on_return_to_menu_pressed() -> void:
	Gm.change_scene("menu")
