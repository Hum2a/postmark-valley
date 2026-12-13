# PhotoMode — free camera, hidden HUD, filters, capture (#74).
# F2 enters/leaves. WASD/arrows or left stick fly, Q/E or triggers go
# down/up, drag with the mouse (or right stick) to look, Shift is fast,
# F cycles filters, Enter saves a PNG to user://photos/. Steam's own
# screenshot key (F12) also works untouched — the overlay captures the
# frame, and with the HUD hidden it captures a clean shot.
extends Node3D

signal exited

const FILTERS: Array[String] = ["None", "Warm postcard", "Mono", "Vivid"]

var active: bool = false
var filter_index: int = 0
var move_speed: float = 8.0
var _camera: Camera3D
var _yaw: float = 0.0
var _pitch: float = -0.2
var _environment: Environment
var _saved_adjustment: Dictionary = {}


static func filter_params(filter_name: String) -> Dictionary:
	match filter_name:
		"Warm postcard":
			return {"brightness": 1.05, "contrast": 1.02, "saturation": 1.15}
		"Mono":
			return {"brightness": 1.0, "contrast": 1.1, "saturation": 0.0}
		"Vivid":
			return {"brightness": 1.02, "contrast": 1.12, "saturation": 1.45}
		_:
			return {"brightness": 1.015, "contrast": 1.035, "saturation": 1.03}


func enter(from_position: Vector3, from_yaw: float, env: Environment) -> void:
	active = true
	_environment = env
	if _camera == null:
		_camera = Camera3D.new()
		_camera.fov = 60.0
		add_child(_camera)
	_camera.global_position = from_position + Vector3(0, 2.2, 0) \
		+ Vector3(sin(from_yaw), 0, cos(from_yaw)) * 6.0
	_yaw = from_yaw
	_pitch = -0.18
	_apply_rotation()
	_camera.current = true
	if env:
		_saved_adjustment = {
			"brightness": env.adjustment_brightness,
			"contrast": env.adjustment_contrast,
			"saturation": env.adjustment_saturation}
	_apply_filter()


func exit() -> void:
	active = false
	if _environment and not _saved_adjustment.is_empty():
		_environment.adjustment_brightness = _saved_adjustment["brightness"]
		_environment.adjustment_contrast = _saved_adjustment["contrast"]
		_environment.adjustment_saturation = _saved_adjustment["saturation"]
	exited.emit()


func camera_pose() -> Dictionary:
	return {"position": _camera.global_position if _camera else Vector3.ZERO,
		"yaw": _yaw, "pitch": _pitch}


func set_camera_pose(pose: Dictionary) -> void:
	if _camera == null:
		return
	_camera.global_position = pose["position"]
	_yaw = float(pose["yaw"])
	_pitch = float(pose["pitch"])
	_apply_rotation()


func cycle_filter() -> String:
	filter_index = (filter_index + 1) % FILTERS.size()
	_apply_filter()
	return FILTERS[filter_index]


func _apply_filter() -> void:
	if _environment == null:
		return
	var params := filter_params(FILTERS[filter_index])
	_environment.adjustment_enabled = true
	_environment.adjustment_brightness = params["brightness"]
	_environment.adjustment_contrast = params["contrast"]
	_environment.adjustment_saturation = params["saturation"]


func _apply_rotation() -> void:
	if _camera:
		_camera.rotation = Vector3(_pitch, _yaw, 0)


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion \
			and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var motion := event as InputEventMouseMotion
		_yaw -= motion.relative.x * 0.004
		_pitch = clampf(_pitch - motion.relative.y * 0.004, -1.4, 1.4)
		_apply_rotation()


func _process(delta: float) -> void:
	if not active or _camera == null:
		return
	# Right stick look.
	var look := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X),
		Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if look.length() > 0.2:
		_yaw -= look.x * delta * 1.8
		_pitch = clampf(_pitch - look.y * delta * 1.4, -1.4, 1.4)
		_apply_rotation()
	var speed := move_speed * (3.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	var forward := -_camera.global_transform.basis.z
	var right := _camera.global_transform.basis.x
	var move := Vector3.ZERO
	if Input.is_action_pressed("pedal_forward"):
		move += forward
	if Input.is_action_pressed("pedal_back"):
		move -= forward
	if Input.is_action_pressed("steer_right"):
		move += right
	if Input.is_action_pressed("steer_left"):
		move -= right
	if Input.is_key_pressed(KEY_E) or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER):
		move += Vector3.UP
	if Input.is_key_pressed(KEY_Q) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER):
		move -= Vector3.UP
	if move.length() > 0.01:
		_camera.global_position += move.normalized() * speed * delta
		_camera.global_position.y = clampf(_camera.global_position.y, 0.4, 60.0)


func capture(viewport: Viewport) -> String:
	# Saves a PNG under user://photos/ and returns its path ("" on failure).
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path("user://photos"))
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://photos/postmark-%s.png" % stamp
	var img := viewport.get_texture().get_image()
	return path if img.save_png(path) == OK else ""


static func self_test() -> Array[String]:
	var failures: Array[String] = []
	if float(filter_params("Mono")["saturation"]) != 0.0:
		failures.append("mono filter must desaturate fully")
	if float(filter_params("Vivid")["saturation"]) <= 1.0:
		failures.append("vivid filter must boost saturation")
	if FILTERS.size() < 3:
		failures.append("photo mode needs at least 3 filters")
	return failures
