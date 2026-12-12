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
# Menus/title turn this off; the bike coasts to a stop and ignores input.
var controls_enabled: bool = true

var speed: float = 0.0
var _steer_visual: float = 0.0
var _prev_yaw: float = 0.0
var _bike_body: Node3D
var _cam_rig: Node3D
var _camera: Camera3D
var _wheel_hubs: Array[Node3D] = []
var _leg_left: Node3D
var _leg_right: Node3D
var _basket_parcels: Array[MeshInstance3D] = []
var _headlamp: SpotLight3D
var _pedal_angle: float = 0.0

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
	var frame := Color(0.78, 0.22, 0.2)
	var chrome := Color(0.78, 0.8, 0.84)
	# Frame tubes between real points: rear axle, crank, seat, head tube.
	var rear := Vector3(0, 0.35, 0.55)
	var front := Vector3(0, 0.35, -0.58)
	var crank := Vector3(0, 0.34, 0.08)
	var seat_top := Vector3(0, 0.98, 0.28)
	var head_tube := Vector3(0, 0.95, -0.44)
	_tube(_bike_body, rear, crank, 0.035, frame)
	_tube(_bike_body, crank, seat_top, 0.04, frame)
	_tube(_bike_body, seat_top, head_tube, 0.04, frame)
	_tube(_bike_body, crank, head_tube, 0.04, frame)
	_tube(_bike_body, head_tube, front, 0.03, chrome)
	_tube(_bike_body, rear, seat_top, 0.028, frame)
	# Saddle, handlebar with grips, bell.
	_add_box(_bike_body, Vector3(0.3, 0.09, 0.42), seat_top + Vector3(0, 0.06, 0.03), Color(0.4, 0.28, 0.2))
	_tube(_bike_body, head_tube, head_tube + Vector3(0, 0.16, 0.1), 0.03, chrome)
	_tube(_bike_body, head_tube + Vector3(-0.34, 0.18, 0.14), head_tube + Vector3(0.34, 0.18, 0.14), 0.028, chrome)
	for sx in [-0.36, 0.36]:
		_tube(_bike_body, head_tube + Vector3(sx - signf(sx) * 0.09, 0.18, 0.14),
			head_tube + Vector3(sx, 0.18, 0.14), 0.04, Color(0.25, 0.2, 0.18))
	var bell := MeshInstance3D.new()
	var bell_mesh := SphereMesh.new()
	bell_mesh.radius = 0.06
	bell_mesh.height = 0.09
	bell.mesh = bell_mesh
	bell.position = head_tube + Vector3(0.16, 0.24, 0.12)
	bell.material_override = _mat(Color(0.92, 0.76, 0.3))
	_bike_body.add_child(bell)
	# Front basket; parcels appear in it as you collect them.
	_add_box(_bike_body, Vector3(0.62, 0.4, 0.44), Vector3(0, 0.82, -0.72), Color(0.5, 0.38, 0.24))
	_add_box(_bike_body, Vector3(0.68, 0.09, 0.5), Vector3(0, 1.04, -0.72), Color(0.6, 0.45, 0.28))
	for i in 3:
		var parcel := _add_box(_bike_body, Vector3(0.4, 0.3, 0.34),
			Vector3(-0.14 + float(i) * 0.14, 1.12 + float(i % 2) * 0.1, -0.72),
			Color(0.8, 0.62, 0.4))
		parcel.rotation.y = float(i) * 0.4
		parcel.visible = false
		_basket_parcels.append(parcel)
	# Headlamp for after dark.
	_headlamp = SpotLight3D.new()
	_headlamp.position = Vector3(0, 0.95, -0.62)
	_headlamp.rotation_degrees = Vector3(-8.0, 180.0, 0.0)
	_headlamp.spot_range = 16.0
	_headlamp.spot_angle = 34.0
	_headlamp.light_color = Color(1.0, 0.88, 0.62)
	_headlamp.light_energy = 0.0
	_bike_body.add_child(_headlamp)
	_add_wheel(rear)
	_add_wheel(front)
	# Rider: leaning torso, arms to the bars, pedalling legs, cap and scarf.
	var uniform := Color(0.18, 0.32, 0.62)
	var skin := Color(0.95, 0.8, 0.65)
	var torso := _add_box(_bike_body, Vector3(0.44, 0.62, 0.3), Vector3(0, 1.32, 0.16), uniform)
	torso.rotation.x = deg_to_rad(-16.0)
	_add_box(_bike_body, Vector3(0.46, 0.16, 0.34), Vector3(0, 1.06, 0.24), Color(0.16, 0.2, 0.34))
	for sx in [-0.3, 0.3]:
		_tube(_bike_body, Vector3(sx, 1.52, 0.02), head_tube + Vector3(sx, 0.18, 0.14), 0.07, uniform)
		var hand := MeshInstance3D.new()
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.075
		hand_mesh.height = 0.15
		hand.mesh = hand_mesh
		hand.position = head_tube + Vector3(sx, 0.18, 0.14)
		hand.material_override = _mat(skin)
		_bike_body.add_child(hand)
	_leg_left = _make_leg(-0.17, crank, uniform)
	_leg_right = _make_leg(0.17, crank, uniform)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.23
	sphere.height = 0.46
	head.mesh = sphere
	head.position = Vector3(0, 1.82, 0.02)
	head.material_override = _mat(skin)
	_bike_body.add_child(head)
	for sx in [-0.09, 0.09]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.032
		eye_mesh.height = 0.064
		eye.mesh = eye_mesh
		eye.position = Vector3(sx, 1.86, -0.2)
		eye.material_override = _mat(Color(0.15, 0.12, 0.1))
		_bike_body.add_child(eye)
	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.24
	cap_mesh.bottom_radius = 0.25
	cap_mesh.height = 0.13
	cap.mesh = cap_mesh
	cap.position = Vector3(0, 2.0, 0.03)
	cap.material_override = _mat(uniform)
	_bike_body.add_child(cap)
	_add_box(_bike_body, Vector3(0.4, 0.045, 0.3), Vector3(0, 1.95, -0.24), uniform)
	var scarf := _add_box(_bike_body, Vector3(0.34, 0.14, 0.36), Vector3(0, 1.62, 0.05), Color(0.85, 0.3, 0.28))
	scarf.rotation.x = deg_to_rad(-10.0)


func _make_leg(x: float, crank: Vector3, colour: Color) -> Node3D:
	# Leg pivots at the hip; Main/bike physics swings it as you pedal.
	var hip := Node3D.new()
	hip.position = Vector3(x, 1.08, 0.22)
	_bike_body.add_child(hip)
	_tube_local(hip, Vector3.ZERO, Vector3(0, -0.42, -0.12), 0.085, colour)
	_tube_local(hip, Vector3(0, -0.42, -0.12), Vector3(0, -0.72, 0.02), 0.07, colour)
	_add_box(hip, Vector3(0.13, 0.08, 0.3), Vector3(0, -0.74, -0.04), Color(0.25, 0.2, 0.18))
	return hip


func _tube(parent: Node3D, from: Vector3, to: Vector3, radius: float, colour: Color) -> void:
	_tube_local(parent, from, to, radius, colour)


func _tube_local(parent: Node3D, from: Vector3, to: Vector3, radius: float, colour: Color) -> void:
	var length := from.distance_to(to)
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = (from + to) * 0.5
	mi.material_override = _mat(colour)
	var dir := (to - from).normalized()
	if absf(dir.dot(Vector3.UP)) < 0.999:
		mi.transform.basis = Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, PI / 2.0)
	parent.add_child(mi)


func set_parcels(count: int) -> void:
	for i in _basket_parcels.size():
		_basket_parcels[i].visible = i < count


func set_headlamp(on: bool) -> void:
	if _headlamp:
		_headlamp.light_energy = 2.6 if on else 0.0


func _add_wheel(pos: Vector3) -> void:
	var hub := Node3D.new()
	hub.position = pos
	_bike_body.add_child(hub)
	var wheel := MeshInstance3D.new()
	var tyre := TorusMesh.new()
	tyre.inner_radius = WHEEL_RADIUS - 0.09
	tyre.outer_radius = WHEEL_RADIUS + 0.02
	tyre.rings = 24
	tyre.ring_segments = 10
	wheel.mesh = tyre
	wheel.rotation.y = PI / 2.0
	wheel.material_override = _mat(Color(0.14, 0.14, 0.16))
	hub.add_child(wheel)
	for i in 3:
		var spoke := _add_box(hub, Vector3(0.035, WHEEL_RADIUS * 1.8, 0.035), Vector3.ZERO,
			Color(0.8, 0.82, 0.86))
		spoke.rotation.x = float(i) * PI / 3.0
	var axle := MeshInstance3D.new()
	var axle_mesh := CylinderMesh.new()
	axle_mesh.top_radius = 0.055
	axle_mesh.bottom_radius = 0.055
	axle_mesh.height = 0.14
	axle.mesh = axle_mesh
	axle.rotation.z = PI / 2.0
	axle.material_override = _mat(Color(0.6, 0.62, 0.66))
	hub.add_child(axle)
	_wheel_hubs.append(hub)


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
	var pedal: float = Input.get_axis("pedal_back", "pedal_forward") if controls_enabled else 0.0
	var steer: float = Input.get_axis("steer_left", "steer_right") if controls_enabled else 0.0
	var braking: bool = Input.is_action_pressed("brake") or not controls_enabled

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
	var jammed := is_on_wall() and absf(steer) > 0.1
	if jammed:
		steer_scale = maxf(low_speed_turn, clampf(absf(speed) / turn_full_lock_speed, 0.0, 1.0))
		if absf(speed) < 2.2:
			var crawl_sign := -1.0 if (pedal < 0.0 or speed < -0.2) else 1.0
			speed = 2.2 * crawl_sign
	elif absf(speed) > 0.35:
		steer_scale = clampf(absf(speed) / turn_full_lock_speed, low_speed_turn, 1.0)
	var steer_amount: float = steer * deg_to_rad(turn_rate_degrees) * steer_scale * delta
	rotate_y(-steer_amount)
	var speed_ratio := clampf(speed / maxf(max_speed, 0.1), -1.0, 1.0)
	_steer_visual = lerpf(_steer_visual, steer * speed_ratio, 8.0 * delta)
	_bike_body.rotation.z = -_steer_visual * deg_to_rad(lean_degrees)
	_bike_body.rotation.x = clampf(speed / maxf(max_speed, 0.1), 0.0, 1.0) * 0.05

	var spin: float = (speed / WHEEL_RADIUS) * delta
	for hub in _wheel_hubs:
		hub.rotate_x(-spin)
	# Legs pedal with the cranks; they rest when you coast to a stop.
	_pedal_angle += speed * 1.9 * delta
	if _leg_left:
		_leg_left.rotation.x = sin(_pedal_angle) * 0.55 * clampf(absf(speed) / 3.0, 0.0, 1.0)
	if _leg_right:
		_leg_right.rotation.x = sin(_pedal_angle + PI) * 0.55 * clampf(absf(speed) / 3.0, 0.0, 1.0)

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
	# Camera collision: pull in rather than clipping through a cottage wall.
	if is_inside_tree() and _cam_rig:
		var desired: Vector3 = _cam_rig.to_global(target)
		var origin := global_position + Vector3(0, 1.45, 0)
		var query := PhysicsRayQueryParameters3D.create(origin, desired)
		query.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var frac := clampf(origin.distance_to(hit["position"]) / maxf(origin.distance_to(desired), 0.01), 0.16, 1.0)
			target.z *= frac * 0.92
			target.y = lerpf(1.6, height, frac)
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
