class_name LobbyMenu extends Control

const STATUS_STRING := "Current status: %s"

@onready var oid_edit: LineEdit = $Margin/VOuter/TextEdit
@onready var status: Label = $Margin/VOuter/Status
@onready var host_button: Button = $Margin/VOuter/LobbyButtons/Host
@onready var connect_button: Button = $Margin/VOuter/LobbyButtons/Connect
@onready var lobby_label: Label = $Margin/VOuter/Lobby

@onready var send_hello_world: Button = $Margin/VOuter/SendHelloWorld

func _ready() -> void:
	Nm.debug_print_text.connect(func(text: String): lobby_label.text = text)

func _process(_delta: float) -> void:
	status.text = STATUS_STRING % Nm.NETWORKING_MODE.keys()[Nm.curr_status]

func setup_server(oid: String) -> void:
	oid_edit.text = oid
	oid_edit.editable = false
	connect_button.disabled = true
	send_hello_world.visible = true

func client_connected(_addr: String, _port: int) -> void:
	pass

func _on_host_pressed() -> void:
	Nm.server_started.connect(setup_server)
	Nm.noray_server_init()

func _on_connect_pressed() -> void:
	Nm.client_connected.connect(client_connected)
	Nm.noray_connect_to_host(oid_edit.text)

func _on_send_hello_world_pressed() -> void:
	Nm.send_debug_text_rpc("JEBAC NIKODEM SENIOR")
