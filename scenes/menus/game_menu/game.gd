class_name MainGame extends Control

const CAMERA_ID := "0"
const CAMERA_ROT := 90

@onready var exit_button: Button = $MarginView/Outer/ButtonsBox/Exit
@onready var camera_view: TextureRect = $MarginView/Outer/View
@onready var native_camera: NativeCamera = $NativeCamera

var cameras: Array[CameraInfo]
var camera_texture: ImageTexture = null

func _ready() -> void:
	await get_tree().process_frame
	if native_camera.has_camera_permission():
		get_cameras()
	else:
		native_camera.request_camera_permission()

func _exit_tree() -> void:
	stop_camera()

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
	print("Got perms")
	get_cameras()

func _on_native_camera_camera_permission_denied() -> void:
	pass # Replace with function body.

func _on_start_camera_pressed() -> void:
	start_camera()

func _on_stop_camera_pressed() -> void:
	stop_camera()

func _on_exit_pressed() -> void:
	Gm.change_scene("menu")
