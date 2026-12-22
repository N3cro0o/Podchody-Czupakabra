class_name MainMenu extends MarginContainer

@onready var logs: Label = $Logs

func play_button_on_press():
	Gm.change_scene("lobby")

func _on_quit_button_pressed() -> void:
	Gm.quit_game()

func _on_upnp_button_pressed() -> void:
	var upnp = UPNP.new()
	var err = upnp.discover()
	print(err)
	upnp.add_port_mapping(7777)
	await get_tree().process_frame
	upnp.delete_port_mapping(7777)

func _on_wsocket_button_pressed() -> void:
	pass # Replace with function body.

func _on_get_logs_pressed() -> void:
	var path = "user://logs/godot.log"
	var dir = FileAccess.open(path, FileAccess.READ)
	logs.visible = !logs.visible 
	logs.text = dir.get_as_text()
