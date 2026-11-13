class_name MainGame extends Control

const CAMERA_ID := "0"
const CAMERA_ROT := 90

@onready var exit_button: Button = $MarginView/Outer/ButtonsBox/Exit
@onready var camera_view: TextureRect = $MarginView/Outer/View
@onready var native_camera: NativeCamera = $NativeCamera
@onready var gps_label: Label = $MarginView/Outer/GPSLabel
@onready var gyro_label: Label = $MarginView/Outer/GyroLabel

var cameras: Array[CameraInfo]
var camera_texture: ImageTexture = null
var gps_provider
var gyro_counter := 0

func _ready() -> void:
	await get_tree().process_frame
	# Camera shit
	if native_camera.has_camera_permission():
		get_cameras()
	else:
		native_camera.request_camera_permission()
	await get_tree().process_frame
	# GPS shit
	get_tree().on_request_permissions_result.connect(perm_check)
	if OS.request_permissions() :
		enable_gps()

func _exit_tree() -> void:
	stop_camera()

func _physics_process(_delta: float) -> void:
	var gyro: Vector3 = Input.get_gyroscope()
	if gyro_counter > 60:
		gyro_label.text = str(gyro)
		print(gyro)
		gyro_counter = 0
	else:
		gyro_counter += 1

#region Camera

func get_cameras() -> void:
	cameras = native_camera.get_all_cameras()
	print(cameras)

func update_texture(image: Image) -> void:
	print("Update texture")
	if camera_texture == null:
		camera_texture = ImageTexture.create_from_image(image)
		camera_view.texture = camera_texture
	else:
		camera_texture.update(image)
		
func start_camera() -> void:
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

#endregion
#region Gps

func perm_check(permName, wasGranted):
	if permName == "android.permission.ACCESS_FINE_LOCATION" and wasGranted == true:
		enable_gps()

func enable_gps():
	gps_provider = Engine.get_singleton("PraxisMapperGPSPlugin")
	if gps_provider != null:
		gps_provider.onLocationUpdates.connect(gps_listener)
		print("GPS started listening")
		gps_provider.StartListening()

func gps_listener(dict: Dictionary) -> void:
	print("GPS location:", dict)
	gps_label.text = str(dict)

#endregion

func _on_exit_pressed() -> void:
	Gm.change_scene("menu")
