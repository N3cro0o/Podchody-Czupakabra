class_name GameMaster extends Node

var scenes_dir : Dictionary[String, PackedScene] = {}

enum PLAYER_TYPE {
	SPECTATOR,
	HUNTER,
	RUNAWAY,
	HUNTER_LEADER,
	RUNAWAY_LEADER
}

var player_type := PLAYER_TYPE.SPECTATOR
var debug_mode := false

func _ready() -> void:
	scenes_dir["menu"] = preload("uid://bv1ho1eweofo5")
	scenes_dir["camera_game"] = preload("uid://cs8cunbmd7vuj")
	scenes_dir["lobby"] = preload("uid://ka5duy0afky6")
	debug_mode = OS.is_debug_build() || !OS.has_feature("android")
	print(debug_mode)

func change_scene(scene_name: String) -> void:
	var item = scenes_dir[scene_name]
	if item != null:
		get_tree().call_deferred("change_scene_to_packed", item)

func quit_game() -> void:
	get_tree().quit(0)
