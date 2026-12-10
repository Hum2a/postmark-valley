# BikeController — fast and breezy bike movement.
# CharacterBody3D with a simple custom controller (speed / steer / lean),
# not VehicleBody3D — deliberately light, this is a cosy game, not a car sim.
extends CharacterBody3D
class_name BikeController

signal bell_rung

const MAX_SPEED: float = 14.0
const ACCEL: float = 9.0
const BRAKE_DECEL: float = 18.0
const COAST_DECEL: float = 2.5
const TURN_RATE: float = 1.9
const GRAVITY: float = 20.0

var speed: float = 0.0
var speed_multiplier: float = 1.0
var _steer_visual: float = 0.0
var _bike_body: Node3D

func _ready() -> void:
	_build_visual()
	_build_camera()

func _build_visual() -> void:
	_bike_body = Node3D.new()
	_bike_body.name = "BikeBody"
	add_child(_bike_body)
	# Frame: two boxes, low-poly and simple.
	_add_box(_bike_body, Vector3(0.9, 0.08, 0.08), Vector3(0, 0.62, 0), Color(0.85, 0.25, 0.2))
	_add_box(_bike_body, Vector3(0.08, 0.08, 0.5), Vector3(0, 0.55, 0), Color(0.85, 0.25, 0.2))
	# Wheels: flattened cylinders (axle along X).
	_add_wheel(Vector3(0, 0.35, -0.55))
	_add_wheel(Vector3(0, 0.35, 0.55))
	# Rider: a simple capsule-ish postman (body + head + cap).
	_add_box(_bike_body, Vector3(0.42, 0.55, 0.3), Vector3(0, 1.05, 0.05), Color(0.2, 0.35, 0.65))
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	head.mesh = sphere
	head.position = Vector3(0, 1.55, 0.05)
	head.material_override = _mat(Color(0.95, 0.8, 0.65))
	_bike_body.add_child(head)
	_add_box(_bike_body, Vector3(0.5, 0.07, 0.5), Vector3(0, 1.72, 0.05), Color(0.2, 0.35, 0.65))

func _add_wheel(pos: Vector3) -> void:
	var wheel := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.35
	cyl.bottom_radius = 0.35
	cyl.height = 0.08
	wheel.mesh = cyl
	wheel.rotation_degrees = Vector3(0, 0, 90)
	wheel.position = pos
	wheel.material_override = _mat(Color(0.15, 0.15, 0.15))
	_bike_body.add_child(wheel)

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, colour: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = _mat(colour)
	parent.add_child(mi)
	return mi

func _mat(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 0.85
	return m

func _build_camera() -> void:
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(0, 3.4, 7.0)
	cam.rotation_degrees = Vector3(-14, 0, 0)
	cam.fov = 62.0
	add_child(cam)

func _physics_process(delta: float) -> void:
	var pedal: float = Input.get_axis("pedal_back", "pedal_forward")
	var steer: float = Input.get_axis("steer_left", "steer_right")
	var braking: bool = Input.is_action_pressed("brake")

	if pedal > 0.0:
		speed += ACCEL * pedal * delta
	elif pedal < 0.0:
		speed += ACCEL * pedal * 0.6 * delta  # reversing is slow
	elif braking:
		speed = move_toward(speed, 0.0, BRAKE_DECEL * delta)
	else:
		speed = move_toward(speed, 0.0, COAST_DECEL * delta)

	speed = clampf(speed, -4.0, MAX_SPEED * speed_multiplier)

	# Steering only bites while moving; lean the bike body into the turn.
	var steer_amount: float = steer * TURN_RATE * clampf(absf(speed) / 6.0, 0.0, 1.0) * delta
	rotate_y(-steer_amount)
	_steer_visual = lerpf(_steer_visual, steer * clampf(speed / MAX_SPEED, -1.0, 1.0), 8.0 * delta)
	_bike_body.rotation.z = -_steer_visual * 0.18
	_bike_body.rotation.x = clampf(speed / MAX_SPEED, 0.0, 1.0) * 0.04

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5

	var forward: Vector3 = -global_transform.basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	move_and_slide()

func ring_bell() -> void:
	bell_rung.emit()

func speed_kmh() -> float:
	return speed * 3.6
