class_name MainMenu extends MarginContainer

func play_button_on_press():
	Gm.change_scene("camera_game")

func _on_quit_button_pressed() -> void:
	Gm.quit_game()
