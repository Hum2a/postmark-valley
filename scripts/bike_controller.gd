# BikeController — fast and breezy bike movement.
# CharacterBody3D with a simple custom controller (speed / steer / lean),
# not VehicleBody3D — deliberately light, this is a cosy game, not a car sim.
#
# The numbers below are @export so they show in the Inspector.
# Open scenes/player_bike.tscn, select PlayerBike, and tweak them there.
extends CharacterBody3D
class_name BikeController

signal bell_rung

## Top speed in metres per second. 14 is about 50 km/h — brisk, not a car.
@export var max_speed: float = 14.0
## How hard pedalling speeds you up, in metres per second each second.
## 8 reaches that 50 km/h in under two seconds, so the bike feels eager.
@export var accel: float = 8.0
## Space-bar stop. About one second from top speed — quick, for cottage doors.
@export var brake_decel: float = 14.0
## Slowing down when you let go of W. Low, so the bike glides instead of stalling.
@export var coast_decel: float = 1.6
## How fast the bike can roll backwards, in metres per second.
@export var reverse_speed: float = 4.0
## How sharply you can turn at speed, in degrees per second.
## About 5 metres of turning circle at top speed: village-tight, not a truck.
@export var turn_rate_degrees: float = 160.0
## Speed (m/s) where the steering reaches full strength. Above this the
## turn rate stays the same, so the circle widens a little as you go faster.
@export var turn_full_lock_speed: float = 5.0
## Steering power while you are only just moving, as a fraction of full lock.
## Lets you line up a door without the wheel feeling dead.
@export var low_speed_turn: float = 0.55
## How far the bike visually leans in a turn, in degrees. Big enough to read.
@export var lean_degrees: float = 26.0
## Extra push downhill and drag uphill, so slopes have a feel without a car sim.
## The number is gentle: you can still pedal up the hill.
@export var slope_pull: float = 18.0
## Speed lost when you bonk a wall, so you don't keep a full head of steam
## stored up while pressed against a cottage.
@export var wall_scrub: float = 22.0
## How far the camera sits above the bike when you are rolling slowly.
@export var camera_height: float = 2.35
## Camera height at top speed. A little higher, so the pullback still sees the rider.
@export var camera_height_at_speed: float = 3.0
## How far behind the bike the camera sits when you are rolling slowly.
## Close enough that the rider stays readable.
@export var camera_distance: float = 5.2
## Camera distance at top speed. Pulls back a couple of metres, not a chase-cam zoom-out.
@export var camera_distance_at_speed: float = 7.2
## Field of view at a standstill. A touch wider than a telephoto, so the lane feels open.
@export var camera_fov: float = 64.0
## Field of view at top speed. The widen is what makes 50 km/h feel fast,
## without going so wide the rider turns into a speck.
@export var camera_fov_at_speed: float = 76.0
## How quickly the camera catches back up after a turn.
## Lower trails more. Higher is glued to the bike and feels twitchy.
@export var camera_follow_sharpness: float = 5.0
## How far the bike sticks to the ground over a lip or the hill crest.
## Stops the camera (and the rider) from bouncing off a gentle slope.
@export var floor_snap: float = 0.5

# Set by Main when the bike is on a slow route (the icy hill in winter).
var speed_multiplier: float = 1.0

var speed: float = 0.0
var _steer_visual: float = 0.0
var _prev_yaw: float = 0.0
var _bike_body: Node3D
var _cam_rig: Node3D
var _camera: Camera3D
var _wheels: Array[MeshInstance3D] = []

const WHEEL_RADIUS: float = 0.35


func _ready() -> void:
	# Capsule, not a box: rounded ends slide off corners instead of catching.
	floor_snap_length = floor_snap
	floor_max_angle = deg_to_rad(50.0)
	# Keep our pedal speed on slopes; slope_pull above does the uphill/downhill feel.
	floor_constant_speed = true
	floor_stop_on_slope = true
	# Brushing a corner should slide you along it. Leaving this on glues the
	# bike to the wall, and a cottage corner feels like you got stuck.
	floor_block_on_wall = false
	safe_margin = 0.04
	_build_collision()
	_build_visual()
	_build_camera()
	snap_camera_behind()


func _build_collision() -> void:
	var shape_node := CollisionShape3D.new()
	shape_node.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	# Full height, including the rounded ends. Bottom of the capsule sits on y=0.
	capsule.height = 1.35
	shape_node.shape = capsule
	shape_node.position = Vector3(0.0, capsule.height * 0.5, 0.0)
	add_child(shape_node)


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
	# Hub lays the cylinder on its side. The mesh itself spins around its axle.
	var hub := Node3D.new()
	hub.position = pos
	hub.rotation_degrees = Vector3(0, 0, 90)
	_bike_body.add_child(hub)
	var wheel := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = WHEEL_RADIUS
	cyl.bottom_radius = WHEEL_RADIUS
	cyl.height = 0.08
	wheel.mesh = cyl
	wheel.material_override = _mat(Color(0.15, 0.15, 0.15))
	hub.add_child(wheel)
	# A plain cylinder looks the same spun around its axle. A pale mark on the
	# tyre is what makes the spin readable.
	var mark := MeshInstance3D.new()
	var mark_box := BoxMesh.new()
	mark_box.size = Vector3(0.14, 0.09, 0.22)
	mark.mesh = mark_box
	mark.position = Vector3(0.22, 0.0, 0.0)
	mark.material_override = _mat(Color(0.82, 0.82, 0.8))
	wheel.add_child(mark)
	_wheels.append(wheel)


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
	# Rig is a child, so it stays with the bike, but its yaw lags the steering.
	# That lag is what stops the view snapping like a helmet cam.
	_cam_rig = Node3D.new()
	_cam_rig.name = "CameraRig"
	add_child(_cam_rig)
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.current = true
	_cam_rig.add_child(_camera)


func snap_camera_behind() -> void:
	# Used after a teleport so the camera doesn't swing across the map to catch up.
	_prev_yaw = rotation.y
	if _cam_rig:
		_cam_rig.rotation = Vector3.ZERO
	if _camera:
		_apply_camera_pose(1.0)


func camera_is_behind(min_dot: float = 0.65) -> bool:
	# 1 means the camera is straight behind the bike. 0 is beside it. Negative is in front.
	if _camera == null:
		return false
	var to_cam := _camera.global_position - global_position
	to_cam.y = 0.0
	if to_cam.length() < 0.5:
		return false
	var behind := global_transform.basis.z
	behind.y = 0.0
	if behind.length() < 0.001:
		return false
	return to_cam.normalized().dot(behind.normalized()) >= min_dot


func _physics_process(delta: float) -> void:
	var pedal: float = Input.get_axis("pedal_back", "pedal_forward")
	var steer: float = Input.get_axis("steer_left", "steer_right")
	var braking: bool = Input.is_action_pressed("brake")

	if pedal > 0.0:
		speed += accel * pedal * delta
	elif pedal < 0.0:
		speed += accel * pedal * 0.6 * delta  # reversing is slow
	elif braking:
		speed = move_toward(speed, 0.0, brake_decel * delta)
	else:
		speed = move_toward(speed, 0.0, coast_decel * delta)

	_apply_slope(delta)

	var top: float = max_speed * speed_multiplier
	speed = clampf(speed, -reverse_speed, top)

	# No steering while you're stopped on open ground, otherwise the bike pivots
	# like a turret. Once you're rolling, even slowly, the wheel bites.
	# Pressed into a wall is the exception. Bonking a cottage scrubs speed to
	# zero, and with no steering at zero you can never peel off the door.
	var steer_scale := 0.0
	# Crawl only while you are actually pedalling off the wall. A or D alone
	# must not drive the bike, and Space must still be able to stop it.
	var jammed := is_on_wall() and absf(steer) > 0.1 and absf(pedal) > 0.0 and not braking
	if jammed:
		steer_scale = maxf(low_speed_turn, clampf(absf(speed) / turn_full_lock_speed, 0.0, 1.0))
		if absf(speed) < 2.2:
			speed = 2.2 if pedal > 0.0 else -2.2
	elif absf(speed) > 0.35:
		steer_scale = clampf(absf(speed) / turn_full_lock_speed, low_speed_turn, 1.0)
	var steer_amount: float = steer * deg_to_rad(turn_rate_degrees) * steer_scale * delta
	rotate_y(-steer_amount)
	var speed_ratio := clampf(speed / maxf(max_speed, 0.1), -1.0, 1.0)
	_steer_visual = lerpf(_steer_visual, steer * speed_ratio, 8.0 * delta)
	_bike_body.rotation.z = -_steer_visual * deg_to_rad(lean_degrees)
	_bike_body.rotation.x = clampf(speed / maxf(max_speed, 0.1), 0.0, 1.0) * 0.05

	var spin: float = (speed / WHEEL_RADIUS) * delta
	for wheel in _wheels:
		wheel.rotate_y(-spin)

	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		# A little downward speed keeps the wheels stuck to the hill.
		velocity.y = -1.5

	var forward: Vector3 = -global_transform.basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	move_and_slide()
	_scrub_speed_on_wall(delta)
	_update_camera(delta)


func _apply_slope(delta: float) -> void:
	if not is_on_floor():
		return
	var tilt := Vector3(get_floor_normal().x, 0.0, get_floor_normal().z)
	if tilt.length() < 0.03:
		return
	# The floor normal leans towards the downhill side.
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.001:
		return
	var going_down: float = forward.normalized().dot(tilt.normalized())
	speed += going_down * slope_pull * tilt.length() * delta


func _scrub_speed_on_wall(delta: float) -> void:
	if not is_on_wall():
		return
	var horiz := Vector2(velocity.x, velocity.z).length()
	if horiz < absf(speed) * 0.7:
		speed = move_toward(speed, 0.0, wall_scrub * delta)


func _update_camera(delta: float) -> void:
	if _cam_rig == null or _camera == null:
		return
	# The rig is parented to the bike, so a turn just swung the camera with us.
	# Undo that swing, then ease back to straight-behind. No spring overshoot,
	# which is what reads as camera jitter.
	var yaw_delta := wrapf(rotation.y - _prev_yaw, -PI, PI)
	_prev_yaw = rotation.y
	_cam_rig.rotation.y = wrapf(_cam_rig.rotation.y - yaw_delta, -PI, PI)
	var follow := 1.0 - exp(-camera_follow_sharpness * delta)
	_cam_rig.rotation.y = lerp_angle(_cam_rig.rotation.y, 0.0, follow)
	_apply_camera_pose(follow)


func _apply_camera_pose(blend: float) -> void:
	var t := clampf(absf(speed) / maxf(max_speed, 0.1), 0.0, 1.0)
	# Smoothstep: FOV and pullback ease in, they don't pop at the first pedal.
	var speed_feel := t * t * (3.0 - 2.0 * t)
	var dist := lerpf(camera_distance, camera_distance_at_speed, speed_feel)
	var height := lerpf(camera_height, camera_height_at_speed, speed_feel)
	var target := Vector3(0.0, height, dist)
	if blend >= 1.0:
		_camera.position = target
	else:
		_camera.position = _camera.position.lerp(target, clampf(blend, 0.0, 1.0))
	_camera.fov = lerpf(camera_fov, camera_fov_at_speed, speed_feel)
	# Look down at the rider's chest. Positive pitch would aim at the sky.
	var look_height := 1.15
	_camera.rotation = Vector3(-atan2(height - look_height, dist), 0.0, 0.0)


func ring_bell() -> void:
	bell_rung.emit()


func speed_kmh() -> float:
	# Show the speed you are actually moving, not the speed the pedals are asking for.
	# Bonking a wall then reads as 0 km/h instead of a stuck "50".
	return Vector2(velocity.x, velocity.z).length() * 3.6
