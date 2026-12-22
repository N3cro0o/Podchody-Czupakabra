class_name MainGame extends Control

const CAMERA_ID := "0"
const CAMERA_ROT := 90
const EARTH_R := 6_371_000.0
const CIELAB_JND = 2.3

@onready var exit_button: Button = $MarginView/Outer/ButtonsBox/Exit
@onready var hint_button: Button = $MarginView/Outer/ButtonsBox/Hint
@onready var camera_view: TextureRect = $MarginView/Outer/View
@onready var native_camera: NativeCamera = $NativeCamera
@onready var gps_label: Label = $MarginView/Outer/GPSLabel
@onready var gyro_label: Label = $MarginView/Outer/GyroLabel
@onready var gps_timer: Timer = $GPSTimer
@onready var hint_timer: Timer = $HintTimer
@onready var distance_timer: Timer = $DistanceTimer
@onready var target_box: CenterContainer = $MarginView/Outer/View/TargetBox
@onready var debug_label: Label = $MarginView/Outer/View/DebugLabel

@onready var invisimals: HBoxContainer = $MarginView/Outer/Hint/Invisimals
@onready var invisimals_colour: ColorRect = $MarginView/Outer/Hint/Invisimals/ColorRect
@onready var invisimals_precision_label: Label = $MarginView/Outer/Hint/Invisimals/PrecisionColourLabel

@onready var hunter_distance_box: CenterContainer = $MarginView/Outer/Hint/HunterDistanceBox
@onready var distance_label: Label = $MarginView/Outer/Hint/HunterDistanceBox/Distance

var cameras: Array[CameraInfo]
var camera_texture: ImageTexture = null
var camera_started := false
var gps_provider
var gps_location_dict

var debug_timer := 0
var current_hint: Gm.HintProperties
var hint_ticks := 0
var cielab_invisimals_colour: Vector3
var invisimals_precision = 1.0

var rotation_vec := Vector3.ZERO
var pitch: float = 0.0
var roll: float = 0.0
var yaw: float = 0.0
var initial_yaw : float = 0.0
var k : float = 0.98

func _ready() -> void:
	get_tree().on_request_permissions_result.connect(perm_check)
	Gm.started_hint.connect(_on_gm_recieved_hint)
	Gm.ended_hint.connect(_on_gm_finished_hint)
	
	hint_button.visible = !Gm.is_hunter()
	hunter_distance_box.visible = !Gm.is_hunter()
	if Gm.is_hunter():
		distance_timer.start()
	else:
		Nm.network_hunter_location_recieved.connect(_on_hunter_location_recieved)
	if !OS.has_feature("android"):
		return
	await get_tree().process_frame
	# Camera shit
	if native_camera.has_camera_permission():
		get_cameras()
		start_camera()
	else:
		native_camera.request_camera_permission()
	# Magneto guano
	var magnet: Vector3 = Input.get_magnetometer()
	initial_yaw = atan2(-magnet.x, magnet.z) 
	# GPS shit check
	var array := OS.get_granted_permissions()
	if array.has("android.permission.ACCESS_FINE_LOCATION"):
		enable_gps()
		gps_timer.call_deferred("stop")

func _exit_tree() -> void:
	stop_camera()
	Gm.recieved_hint.disconnect(_on_gm_recieved_hint)
	if !Gm.is_hunter():
		Nm.network_hunter_location_recieved.disconnect(_on_hunter_location_recieved)

func _physics_process(delta: float) -> void:
	rotation_vec = get_rotation_vec(delta)
	if current_hint != null && Gm.hint_status == Gm.HINT_STAGES.WALK && Gm.is_hunter():
		var delta_vec = current_hint.location - get_location_vector()
		var distance = Gm.haversine_formula(current_hint.location, get_location_vector()) * EARTH_R
		var yaw_target = Vector2.UP.angle_to(delta_vec)
		yaw_target = yaw_target - rotation_vec.y
		target_box.rotation = yaw_target
		if distance < 20:
			Gm.hint_status = Gm.HINT_STAGES.SOLVE
			target_box.visible = false
			match current_hint.hint_type:
				Gm.HINT_TYPES.INVISIMALS:
					invisimals.visible = true
					invisimals_colour.color = current_hint.invisimals_colour
					var xyz = Gm.rgb_to_xyz(current_hint.invisimals_colour)
					cielab_invisimals_colour = Gm.xyz_to_lab(xyz)
				_:
					print("Not implemented")
	if debug_timer > 30:
		var str_vec = "Rotation vec: %s" % rotation_vec
		var prec_str = "%0.3f" % invisimals_precision
		debug_label_update()
		gyro_label.text = str_vec
		invisimals_precision_label.text = prec_str
		debug_timer = 0
	else:
		debug_timer += 1
	if current_hint != null && current_hint.hint_type != Gm.HINT_TYPES.NOTHING && Gm.hint_status == Gm.HINT_STAGES.SOLVE:
		const MIN := 1.0
		const MAX := 10.0
		hint_ticks += 1
		# 60 ticks = 1 sec. Divide by 120 secs to get 2 mins. Sub 60 secs to wait 1 minute. And clamp
		if current_hint.hint_type == Gm.HINT_TYPES.INVISIMALS:
			invisimals_precision = clampf(lerpf(MIN, MAX, (hint_ticks / 60.0) / 120.0 - 60.0), MIN, MAX)

func debug_label_update():
	debug_label.text = "initial_yaw: %0.2f\nrotation_vec: %v\nposition: %v\nGm.hint_status: %s\ninvisimals_precision: %0.2f\n" % \
		[initial_yaw, rotation_vec, get_location_vector(), Gm.hint_status, invisimals_precision]
	debug_label.text += "gps_timer: %0.2f\nhint_timer: %0.2f\ndistance_timer: %0.2f\n" % [gps_timer.time_left, hint_timer.time_left, distance_timer.time_left]
	var type = Gm.HINT_TYPES.NOTHING
	var location = get_location_vector()
	if current_hint != null:
		type = current_hint.hint_type
		location = current_hint.location
	debug_label.text += "current_hint: %s\ncurrent_hint.type: %d\ncurrent_hint.location: %v" % [current_hint != null, type, location]

func get_rotation_vec(delta: float) -> Vector3:
	var magneto := Input.get_magnetometer().rotated(-Vector3.FORWARD, rotation_vec.z).rotated(Vector3.RIGHT, rotation_vec.x)
	var grav: Vector3 = Input.get_gravity()
	var roll_acc = atan2(-grav.x, -grav.y) 
	grav = grav.rotated(-Vector3.FORWARD, rotation_vec.z)
	var pitch_acc = atan2(grav.z, -grav.y)
	var yaw_magnet = atan2(-magneto.x, magneto.z)
	var gyro: Vector3 = Input.get_gyroscope().rotated(-Vector3.FORWARD, roll)
	pitch = lerp_angle(pitch_acc, pitch + gyro.x * delta, k)
	yaw = lerp_angle(yaw_magnet, yaw + gyro.y * delta, k)
	roll = lerp_angle(roll_acc, roll + gyro.z * delta, k)
	return Vector3(pitch, yaw - initial_yaw, roll)

func get_location_vector() -> Vector2:
	if gps_location_dict == null || gps_location_dict.keys().size() == 0:
		return Vector2.ZERO
	return Vector2(gps_location_dict["longitude"], gps_location_dict["latitude"])

#region Camera

func get_cameras() -> void:
	cameras = native_camera.get_all_cameras()
	print(cameras)

func update_texture(image: Image) -> void:
	if camera_texture == null:
		camera_texture = ImageTexture.create_from_image(image)
		camera_view.texture = camera_texture
		get_middle_colour(image)
	else:
		camera_texture.update(image)
		get_middle_colour(image)

func start_camera() -> void:
	if camera_started:
		return
	print("Request start camera")
	var request = native_camera.create_feed_request()
	request.set_camera_id(cameras[0].get_camera_id())
	print(request.get_raw_data())
	native_camera.start(request)

func stop_camera() -> void:
	print("Request stop camera")
	native_camera.stop()
	camera_view.texture = load("uid://dur7vjqxwsjo8")
	camera_texture = null

func get_middle_colour(image: Image) -> void:
	var middle_point = image.get_size() / 2
	var colour = image.get_pixelv(middle_point)
	if current_hint != null && current_hint.hint_type == Gm.HINT_TYPES.INVISIMALS && Gm.hint_status == Gm.HINT_STAGES.SOLVE:
		# We are gonna use here CIE76 to determine colour diffrence. It's the most basic
		# and the faster algo from CIE family. CIEDE2000 is overkill
		var xyz_colour = Gm.rgb_to_xyz(colour)
		var lab_colour = Gm.xyz_to_lab(xyz_colour)
		var distance = cielab_invisimals_colour.distance_to(lab_colour)
		if distance <= 2 * CIELAB_JND * invisimals_precision:
			Gm.finish_hint()

func _on_native_camera_frame_available(a_info: FrameInfo) -> void:
	var i = a_info.get_image()
	if !i.is_empty():
		call_deferred("update_texture", i)

func _on_native_camera_camera_permission_granted() -> void:
	print("Got cam perms")
	get_cameras()

func _on_native_camera_camera_permission_denied() -> void:
	pass # Replace with function body.

func _on_start_camera_pressed() -> void:
	start_camera()

func _on_stop_camera_pressed() -> void:
	stop_camera()

func _on_gps_timer_timeout() -> void:
	if !OS.has_feature("android"):
		gps_timer.call_deferred("stop")
		return
	if OS.request_permissions() :
		enable_gps()

#endregion
#region Gps

func perm_check(permName, wasGranted):
	if permName == "android.permission.ACCESS_FINE_LOCATION" and wasGranted == true:
		enable_gps()
		gps_timer.call_deferred("stop")
	if permName == "android.permission.CAMERA" and wasGranted == true:
		get_cameras()
		start_camera()

func enable_gps():
	gps_provider = Engine.get_singleton("PraxisMapperGPSPlugin")
	if gps_provider != null:
		gps_provider.onLocationUpdates.connect(gps_listener)
		print("GPS started listening")
		gps_provider.StartListening()

func gps_listener(dict: Dictionary) -> void:
	gps_location_dict = dict
	gps_label.text = str(dict)

#endregion

func _on_exit_pressed() -> void:
	Gm.change_scene("lobby")

func _on_hint_pressed() -> void:
	var pos_vec = get_location_vector()
	if camera_texture == null:
		var image = Image.load_from_file("res://images/UI/arrow.png")
		camera_texture = ImageTexture.create_from_image(image)
	Gm.send_random_hint(camera_texture.get_image(), pos_vec)

func _on_hint_timer_timeout() -> void:
	pass # Replace with function body.

func _on_gm_recieved_hint(hint: Gm.HintProperties) -> void:
	current_hint = hint
	target_box.visible = true

func _on_gm_finished_hint() -> void:
	hint_ticks = 0
	cielab_invisimals_colour = Vector3.ZERO
	invisimals_precision = 1.0
	current_hint = null

func _on_distance_timer_timeout() -> void:
	Nm.send_hunter_location(get_location_vector())

func _on_hunter_location_recieved(vec: Vector2) -> void:
	var our_vec = get_location_vector()
	var distance = Gm.haversine_formula(vec, our_vec) * EARTH_R
	distance_label.text = "Distance from hunters: %0.2f m!" % distance
	if distance < 10.0:
		Gm.game_over()
