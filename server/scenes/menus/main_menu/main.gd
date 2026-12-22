extends Control

@onready var host_button: Button = $Margin/Center/ButtonsBox/Host
@onready var disconnect_button: Button = $Margin/Center/ButtonsBox/Disconnect
@onready var status_label: Label = $Margin/Center/Status
@onready var oid_label: Label = $Margin/Center/Oid
@onready var runaways_lobby_label: Label = $Margin/Center/LobbyBox/Runaways
@onready var hunters_lobby_label: Label = $Margin/Center/LobbyBox/Hunters

func _ready() -> void:
	Nm.player_lobby_information_recieved.connect(update_lobby_label)
	Nm.disconnected.connect(disconnected)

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

func setup_server(oid: String) -> void:
	oid_label.text = oid
	#oid_edit.editable = false
	#connect_button.disabled = true
	host_button.disabled = false
	disconnect_button.disabled = true
	#start_game_button.visible = true
	update_lobby_label(Nm.peers_connected, Nm.peers_connected_status)

func disconnected() -> void:
	host_button.disabled = true
	disconnect_button.disabled = false
	#connect_button.disabled = false
	#oid_edit.editable = true
	#oid_edit.text = ""
	#start_game_button.visible = false
	# Signals
	if Nm.server_started.is_connected(setup_server):
		Nm.server_started.disconnect(setup_server)
	#if Nm.client_connected.is_connected(client_connected):
		#Nm.client_connected.disconnect(client_connected)

func _on_host_pressed() -> void:
	Nm.server_started.connect(setup_server)
	Nm.noray_server_init()

func _on_disconnect_pressed() -> void:
	Nm.disconnect_from_host()
