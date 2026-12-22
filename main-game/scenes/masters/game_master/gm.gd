class_name GameMaster extends Node

var scenes_dir : Dictionary[String, PackedScene] = {}

enum PLAYER_TYPE {
	SPECTATOR,
	HUNTER,
	RUNAWAY,
	HUNTER_LEADER,
	RUNAWAY_LEADER
}

enum HINT_TYPES {
	NOTHING,
	SLENDERMAN,
	INVISIMALS,
	TIC_TAC_TOE,
	PUZZLE
}

enum HINT_STAGES {
	NONE,
	WALK,
	SOLVE
}

class HintProperties:
	var hint_type := HINT_TYPES.NOTHING
	var invisimals_colour := Color.WHITE
	var location := Vector2.ZERO
	
	static func from_dictionary(dict: Dictionary) -> HintProperties:
		var hint = HintProperties.new()
		hint.hint_type = dict["hint_type"]
		var r = dict["invisimals_colour_r"]
		var g = dict["invisimals_colour_g"]
		var b = dict["invisimals_colour_b"] 
		var a = dict["invisimals_colour_a"]
		hint.invisimals_colour = Color(r, g, b, a)
		var x = dict["location_x"]
		var y = dict["location_y"]
		hint.location = Vector2(x, y)
		return hint
	
	func to_dictionary() -> Dictionary:
		var dict = {}
		dict["hint_type"] = hint_type
		dict["invisimals_colour_r"] = invisimals_colour.r
		dict["invisimals_colour_g"] = invisimals_colour.g
		dict["invisimals_colour_b"] = invisimals_colour.b
		dict["invisimals_colour_a"] = invisimals_colour.a
		dict["location_x"] = location.x
		dict["location_y"] = location.y
		return dict

var player_type := PLAYER_TYPE.SPECTATOR
var player_ready := false
var hint_status := HINT_STAGES.NONE
var debug_mode := false
var hint_array: Array[HintProperties] = []

signal recieved_hint(hint: HintProperties)
signal started_hint(hint: HintProperties)
signal ended_hint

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

func is_hunter() -> bool:
	return player_type == PLAYER_TYPE.HUNTER || player_type == PLAYER_TYPE.HUNTER_LEADER

## Not so random for now, we will prepare only one -> colour search
func send_random_hint(image: Image, location: Vector2) -> void:
	if player_type != PLAYER_TYPE.RUNAWAY && player_type != PLAYER_TYPE.RUNAWAY_LEADER:
		return
	var rand_hint = HINT_TYPES.INVISIMALS
	# After rolling for hint prepare data to send
	var hint = HintProperties.new()
	hint.hint_type = rand_hint
	hint.location = location
	match rand_hint:
		HINT_TYPES.INVISIMALS:
			# For colour hint implement random peer 
			var size = image.get_size()
			var x = randi_range(0, size.x)
			var y = randi_range(0, size.y)
			var colour = image.get_pixel(x, y)
			hint.invisimals_colour = colour
		_:
			print("Nothing for now")
	Nm.send_hint(hint)

func on_network_hint_recieved(hint) -> void:
	print(hint.location)
	hint_array.push_back(hint)
	if player_type != PLAYER_TYPE.HUNTER && player_type != PLAYER_TYPE.HUNTER_LEADER:
		return
	recieved_hint.emit(hint)
	if hint_status == HINT_STAGES.NONE:
		start_hint()

func game_over() -> void:
	Nm.send_debug_text_rpc("GAME OVER")

#region Hinty

func start_hint():
	hint_status = HINT_STAGES.WALK
	started_hint.emit(hint_array[0])

func finish_hint():
	hint_status = HINT_STAGES.NONE
	hint_array.pop_front()
	ended_hint.emit()
	await get_tree().process_frame
	if hint_array.size() != 0:
		start_hint()

#endregion

#region Dzika matma

func _hav(phi_rad: float) -> float:
	return (1 - cos(phi_rad)) / 2.0

func haversine_formula(start: Vector2, end: Vector2) -> float:
	var start_rad = Vector2(deg_to_rad(start.x), deg_to_rad(start.y))
	var end_rad = Vector2(deg_to_rad(end.x), deg_to_rad(end.y))
	var delta_rad = end_rad - start_rad
	var hav_phi = _hav(delta_rad.x) + cos(start_rad.x) * cos(end_rad.x) * _hav(delta_rad.y)
	var cos_phi = 1.0 - 2.0 * hav_phi
	return acos(cos_phi)

## Source: https://www.easyrgb.com/en/math.php
func rgb_to_xyz(c: Color) -> Vector3:
	var xyz = Vector3.ZERO
	var lin := c.srgb_to_linear()
	var r = lin.r
	var g = lin.g
	var b = lin.b
	r *= 100
	g *= 100
	b *= 100
	xyz.x = r * 0.4124 + g * 0.3576 + b * 0.1805
	xyz.y = r * 0.2126 + g * 0.7152 + b * 0.0722
	xyz.z = r * 0.0193 + g * 0.1192 + b * 0.9505
	return xyz

## D65, 2 deg
## lab.x -> L, lab.y -> a, lab.z -> b
func xyz_to_lab(c: Vector3) -> Vector3:
	var lab = Vector3.ZERO
	const REF_X := 95.047
	const REF_Y := 100.000
	const REF_Z := 108.883
	const SIXTEEN := 16.0 / 116.0
	var x = c.x / REF_X
	var y = c.y / REF_Y
	var z = c.z / REF_Z
	if x > 0.008856:
		x = pow(x, 0.33)
	else:
		x = x * 7.787 + SIXTEEN
	if y > 0.008856:
		y = pow(y, 0.33)
	else:
		y = y * 7.787 + SIXTEEN
	if z > 0.008856:
		z = pow(z, 0.33)
	else:
		z = z * 7.787 + SIXTEEN
	lab.x = (116 * y) - 16
	lab.y = 500 * (x - y)
	lab.z = 200 * (y - z)
	return lab

#endregion
