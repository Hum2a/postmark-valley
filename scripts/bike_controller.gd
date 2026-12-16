# BikeController — fast and breezy bike movement.
# CharacterBody3D with a simple custom controller (speed / steer / lean),
# not VehicleBody3D — deliberately light, this is a cosy game, not a car sim.
#
# The numbers below are @export so they show in the Inspector.
# Open scenes/player_bike.tscn, select PlayerBike, and tweak them there.
extends CharacterBody3D
class_name BikeController

signal bell_rung
signal bonked(strength: float)
signal freewheel_tick

## Top speed in metres per second. 14 is about 50 km/h — brisk, not a car.
@export var max_speed: float = 14.0
## How hard pedalling speeds you up, in metres per second each second.
## The quick pickup keeps short village rides lively without raising top speed.
@export var accel: float = 8.8
## Space-bar stop. About one second from top speed — quick, for cottage doors.
@export var brake_decel: float = 14.0
## Slowing down when you let go of W. Low, so the bike glides instead of stalling.
@export var coast_decel: float = 1.5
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
## Extra speed gravity may give you downhill, above max_speed (MUD-155).
## Capped, so the hill is a treat, not a launch ramp.
@export var downhill_bonus: float = 3.5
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
var grip_multiplier: float = 1.0  # surface grip (MUD-164): ice < 1 < road
var surface_name: String = "road"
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
var _headlamp_target: float = 0.0
var _lamp_cone: MeshInstance3D
var _pedal_angle: float = 0.0
var _front_assembly: Node3D
var _basket: Node3D
var _rider: Node3D
var _scarf_tail: MeshInstance3D
var _cranks: Array[Node3D] = []
var _dust: CPUParticles3D
var _lean: float = 0.0
var _pitch: float = 0.0
var _suspension: float = 0.0
var _distance: float = 0.0
var _camera_collision_frac: float = 1.0
var _camera_look: Vector3 = Vector3(0, 1.15, 0)
var _bell_shake: float = 0.0
# F3 feel-tuning overlay (debug builds only, MUD-153).
var _overlay: CanvasLayer
var _overlay_readout: Label
var _overlay_sliders: Dictionary = {}
# Free camera (MUD-157). Sensitivity/invert are the hooks for U16 settings.
var camera_sensitivity: float = 1.0
var camera_invert_y: bool = false
var _cam_orbit_yaw: float = 0.0
var _cam_orbit_pitch: float = 0.0  # radians, clamped; camera stays above ground
var _cam_idle: float = 99.0
var _wobble: float = 0.0  # rider wobble after a bonk, decays
var _bonk_cooldown: float = 0.0
var bonk_count: int = 0
var _was_airborne: bool = false
var _squash: float = 0.0
var hop_count: int = 0
var _downhill_factor: float = 0.0  # 0 flat/uphill, 1 steep downhill
var _tick_timer: float = 0.0
# Speed sensation (MUD-154). reduce_motion is the hook for the U15 setting.
var reduce_motion: bool = false
var _wind_streaks: CanvasLayer
var _streak_lines: Array[ColorRect] = []
var wind_amount: float = 0.0  # 0 below 70% top speed, 1 flat-out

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
	_build_feel_overlay()
	_build_wind_streaks()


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
	_paint_mat = _mat(frame)
	_bell_mat = _mat(Color(0.92, 0.76, 0.3))
	_basket_mat = _mat(Color(0.5, 0.38, 0.24))
	var chrome := Color(0.78, 0.8, 0.84)
	# Frame tubes between real points: rear axle, crank, seat, head tube.
	var rear := Vector3(0, 0.35, 0.55)
	var front := Vector3(0, 0.35, -0.58)
	var crank := Vector3(0, 0.34, 0.08)
	var seat_top := Vector3(0, 0.98, 0.28)
	var head_tube := Vector3(0, 0.95, -0.44)
	_tube(_bike_body, rear, crank, 0.035, frame).material_override = _paint_mat
	_tube(_bike_body, crank, seat_top, 0.04, frame).material_override = _paint_mat
	_tube(_bike_body, seat_top, head_tube, 0.04, frame).material_override = _paint_mat
	_tube(_bike_body, crank, head_tube, 0.04, frame).material_override = _paint_mat
	_front_assembly = Node3D.new()
	_front_assembly.name = "FrontAssembly"
	_front_assembly.position = head_tube
	_bike_body.add_child(_front_assembly)
	_tube(_front_assembly, Vector3.ZERO, front - head_tube, 0.03, chrome)
	_tube(_bike_body, rear, seat_top, 0.028, frame).material_override = _paint_mat
	# Saddle, handlebar with grips, bell.
	_add_box(_bike_body, Vector3(0.3, 0.09, 0.42), seat_top + Vector3(0, 0.06, 0.03), Color(0.4, 0.28, 0.2))
	_tube(_front_assembly, Vector3.ZERO, Vector3(0, 0.16, 0.1), 0.03, chrome)
	_tube(_front_assembly, Vector3(-0.34, 0.18, 0.14), Vector3(0.34, 0.18, 0.14), 0.028, chrome)
	for sx in [-0.36, 0.36]:
		_tube(_front_assembly, Vector3(sx - signf(sx) * 0.09, 0.18, 0.14),
			Vector3(sx, 0.18, 0.14), 0.04, Color(0.25, 0.2, 0.18))
	var bell := MeshInstance3D.new()
	var bell_mesh := SphereMesh.new()
	bell_mesh.radius = 0.06
	bell_mesh.height = 0.09
	bell.mesh = bell_mesh
	bell.name = "Bell"
	bell.position = Vector3(0.16, 0.24, 0.12)
	bell.material_override = _bell_mat
	_front_assembly.add_child(bell)
	# Front basket; parcels appear in it as you collect them.
	_basket = Node3D.new()
	_basket.name = "Basket"
	_basket.position = Vector3(0, -0.13, -0.28)
	_front_assembly.add_child(_basket)
	_add_box(_basket, Vector3(0.62, 0.4, 0.44), Vector3(0, 0, 0), Color(0.5, 0.38, 0.24)).material_override = _basket_mat
	_add_box(_basket, Vector3(0.68, 0.09, 0.5), Vector3(0, 0.22, 0), Color(0.6, 0.45, 0.28))
	for i in 6:
		var parcel := _add_box(_basket, Vector3(0.4, 0.3, 0.34),
			Vector3(-0.14 + float(i) * 0.14, 0.3 + float(i % 2) * 0.1, 0),
			Color(0.8, 0.62, 0.4))
		parcel.rotation.y = float(i) * 0.4
		parcel.visible = false
		_basket_parcels.append(parcel)
	# Headlamp for after dark.
	_headlamp = SpotLight3D.new()
	_headlamp.position = Vector3(0, 0.0, -0.18)
	_headlamp.rotation_degrees = Vector3(-8.0, 180.0, 0.0)
	_headlamp.spot_range = 16.0
	_headlamp.spot_angle = 34.0
	_headlamp.spot_angle_attenuation = 1.35
	_headlamp.light_color = Color(1.0, 0.88, 0.62)
	_headlamp.light_energy = 0.0
	_front_assembly.add_child(_headlamp)
	_lamp_cone = MeshInstance3D.new()
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.08
	cone_mesh.bottom_radius = 1.25
	cone_mesh.height = 4.6
	cone_mesh.radial_segments = 20
	_lamp_cone.mesh = cone_mesh
	_lamp_cone.position = Vector3(0, -0.28, -2.45)
	_lamp_cone.rotation.x = deg_to_rad(96.0)
	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(1.0, 0.86, 0.52, 0.075)
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.no_depth_test = false
	_lamp_cone.material_override = cone_mat
	_lamp_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp_cone.visible = false
	_front_assembly.add_child(_lamp_cone)
	_add_wheel(rear, _bike_body)
	_add_wheel(front - head_tube, _front_assembly)
	# Chain, cranks and pedals.
	_tube(_bike_body, crank + Vector3(0.07, 0.1, 0), rear + Vector3(0.07, 0.08, 0), 0.018, Color(0.25, 0.25, 0.28))
	_tube(_bike_body, crank + Vector3(0.07, -0.1, 0), rear + Vector3(0.07, -0.08, 0), 0.018, Color(0.25, 0.25, 0.28))
	for side in [-1.0, 1.0]:
		var crank_node := Node3D.new()
		crank_node.position = crank + Vector3(side * 0.13, 0, 0)
		_bike_body.add_child(crank_node)
		_add_box(crank_node, Vector3(0.035, 0.34, 0.045), Vector3.ZERO, Color(0.62, 0.64, 0.68))
		_add_box(crank_node, Vector3(0.2, 0.04, 0.16), Vector3(side * 0.05, 0.19, 0), Color(0.22, 0.2, 0.2))
		_cranks.append(crank_node)
	# Dust kicked up by braking and brisk riding.
	_dust = CPUParticles3D.new()
	_dust.position = Vector3(0, 0.18, 0.62)
	_dust.amount = 42
	_dust.lifetime = 0.85
	_dust.emitting = false
	_dust.direction = Vector3(0, 0.55, 1)
	_dust.spread = 28.0
	_dust.initial_velocity_min = 0.7
	_dust.initial_velocity_max = 1.8
	_dust.gravity = Vector3(0, -0.35, 0)
	_dust.scale_amount_min = 0.7
	_dust.scale_amount_max = 1.5
	var dust_mesh := SphereMesh.new()
	dust_mesh.radius = 0.07
	dust_mesh.height = 0.14
	dust_mesh.radial_segments = 7
	dust_mesh.rings = 4
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = Color(0.82, 0.74, 0.58, 0.34)
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mesh.material = dust_mat
	_dust.mesh = dust_mesh
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bike_body.add_child(_dust)
	# Rider: leaning torso, arms to the bars, pedalling legs, cap and scarf.
	var uniform := Color(0.18, 0.32, 0.62)
	var skin := Color(0.95, 0.8, 0.65)
	_rider = Node3D.new()
	_rider.name = "Rider"
	_bike_body.add_child(_rider)
	var torso := _add_box(_rider, Vector3(0.44, 0.62, 0.3), Vector3(0, 1.32, 0.16), uniform)
	torso.rotation.x = deg_to_rad(-16.0)
	_add_box(_rider, Vector3(0.46, 0.16, 0.34), Vector3(0, 1.06, 0.24), Color(0.16, 0.2, 0.34))
	for sx in [-0.3, 0.3]:
		_tube(_rider, Vector3(sx, 1.52, 0.02), head_tube + Vector3(sx, 0.18, 0.14), 0.07, uniform)
		var hand := MeshInstance3D.new()
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.075
		hand_mesh.height = 0.15
		hand.mesh = hand_mesh
		hand.position = head_tube + Vector3(sx, 0.18, 0.14)
		hand.material_override = _mat(skin)
		_rider.add_child(hand)
	_leg_left = _make_leg(-0.17, crank, uniform)
	_leg_right = _make_leg(0.17, crank, uniform)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.23
	sphere.height = 0.46
	head.mesh = sphere
	head.position = Vector3(0, 1.82, 0.02)
	head.material_override = _mat(skin)
	_rider.add_child(head)
	for sx in [-0.09, 0.09]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.032
		eye_mesh.height = 0.064
		eye.mesh = eye_mesh
		eye.position = Vector3(sx, 1.86, -0.2)
		eye.material_override = _mat(Color(0.15, 0.12, 0.1))
		_rider.add_child(eye)
	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.24
	cap_mesh.bottom_radius = 0.25
	cap_mesh.height = 0.13
	cap.mesh = cap_mesh
	cap.position = Vector3(0, 2.0, 0.03)
	cap.material_override = _mat(uniform)
	_rider.add_child(cap)
	_add_box(_rider, Vector3(0.4, 0.045, 0.3), Vector3(0, 1.95, -0.24), uniform)
	var scarf := _add_box(_rider, Vector3(0.34, 0.14, 0.36), Vector3(0, 1.62, 0.05), Color(0.85, 0.3, 0.28))
	scarf.rotation.x = deg_to_rad(-10.0)
	_scarf_tail = _add_box(_rider, Vector3(0.2, 0.5, 0.045), Vector3(0.08, 1.42, 0.28), Color(0.85, 0.3, 0.28))
	_scarf_tail.rotation.x = deg_to_rad(18.0)


func _make_leg(x: float, crank: Vector3, colour: Color) -> Node3D:
	# Leg pivots at the hip; Main/bike physics swings it as you pedal.
	var hip := Node3D.new()
	hip.position = Vector3(x, 1.08, 0.22)
	_rider.add_child(hip)
	_tube_local(hip, Vector3.ZERO, Vector3(0, -0.42, -0.12), 0.085, colour)
	_tube_local(hip, Vector3(0, -0.42, -0.12), Vector3(0, -0.72, 0.02), 0.07, colour)
	_add_box(hip, Vector3(0.13, 0.08, 0.3), Vector3(0, -0.74, -0.04), Color(0.25, 0.2, 0.18))
	return hip


func _tube(parent: Node3D, from: Vector3, to: Vector3, radius: float, colour: Color) -> MeshInstance3D:
	return _tube_local(parent, from, to, radius, colour)


func _tube_local(parent: Node3D, from: Vector3, to: Vector3, radius: float, colour: Color) -> MeshInstance3D:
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
	return mi


func set_parcels(count: int) -> void:
	for i in _basket_parcels.size():
		_basket_parcels[i].visible = i < count


# Basket look per mail type (MUD-186): size/colour from the type data;
# fragile items wobble gently in _physics_process via mail_wobble.
var mail_wobble: float = 0.0
# Cosmetic materials (MUD-195), recoloured by apply_cosmetic().
var _paint_mat: StandardMaterial3D
var _bell_mat: StandardMaterial3D
var _basket_mat: StandardMaterial3D

func apply_cosmetic(kind: String, colour: Array) -> void:
	if colour.size() != 3:
		return
	var c := Color(float(colour[0]), float(colour[1]), float(colour[2]))
	match kind:
		"paint":
			if _paint_mat:
				_paint_mat.albedo_color = c
		"bell":
			if _bell_mat:
				_bell_mat.albedo_color = c
		"basket":
			if _basket_mat:
				_basket_mat.albedo_color = c

func cosmetic_colour(kind: String) -> Color:
	match kind:
		"paint":
			return _paint_mat.albedo_color if _paint_mat else Color.BLACK
		"bell":
			return _bell_mat.albedo_color if _bell_mat else Color.BLACK
		"basket":
			return _basket_mat.albedo_color if _basket_mat else Color.BLACK
	return Color.BLACK

func set_mail_items(items: Array, mail_types: Dictionary) -> void:
	set_parcels(items.size())
	mail_wobble = 0.0
	for i in mini(items.size(), _basket_parcels.size()):
		var info: Dictionary = mail_types.get(items[i].get("type", "parcel"), {})
		var sc := float(info.get("basket_scale", 1.0))
		_basket_parcels[i].scale = Vector3.ONE * sc
		var col: Array = info.get("basket_colour", [0.8, 0.62, 0.4])
		if col.size() == 3:
			_basket_parcels[i].material_override = _mat(Color(col[0], col[1], col[2]))
		mail_wobble = maxf(mail_wobble, float(info.get("wobble", 0.0)))


func set_headlamp(on: bool) -> void:
	_headlamp_target = 2.6 if on else 0.0


func _add_wheel(pos: Vector3, parent: Node3D) -> void:
	var hub := Node3D.new()
	hub.position = pos
	parent.add_child(hub)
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
	# Pale mark on the tyre (from e89277c): a plain dark wheel looks the
	# same spun around its axle, so this is what makes the spin readable.
	var mark := _add_box(hub, Vector3(0.1, 0.12, 0.16), Vector3(0, WHEEL_RADIUS - 0.02, 0),
		Color(0.85, 0.85, 0.82))
	mark.name = "TyreMark"
	for i in 6:
		var spoke := _add_box(hub, Vector3(0.022, WHEEL_RADIUS * 1.82, 0.022), Vector3.ZERO,
			Color(0.8, 0.82, 0.86))
		spoke.rotation.x = float(i) * PI / 6.0
	var guard := MeshInstance3D.new()
	var guard_mesh := TorusMesh.new()
	guard_mesh.inner_radius = WHEEL_RADIUS + 0.025
	guard_mesh.outer_radius = WHEEL_RADIUS + 0.075
	guard_mesh.rings = 24
	guard_mesh.ring_segments = 6
	guard.mesh = guard_mesh
	guard.rotation.y = PI / 2.0
	guard.material_override = _mat(Color(0.68, 0.2, 0.18))
	parent.add_child(guard)
	guard.position = pos + Vector3(0, 0.035, 0)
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
	_camera_collision_frac = 1.0
	_cam_orbit_yaw = 0.0
	_cam_orbit_pitch = 0.0
	_cam_idle = 99.0
	_camera_look = Vector3(0, 1.15, 0)
	if _cam_rig:
		_cam_rig.rotation = Vector3.ZERO
	if _camera:
		_apply_camera_pose(1.0)
	# Physics interpolation is on: without this, the drawn bike/camera
	# interpolate from the pre-teleport transform and streak across the map.
	reset_physics_interpolation()
	if _cam_rig:
		_cam_rig.reset_physics_interpolation()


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


func shape_analogue(raw: float, deadzone: float = 0.15) -> float:
	# Deadzone (centre ignored, stops drift), rescale, gentle expo curve:
	# small tilts steer gently, full tilt still gives full lock.
	var magnitude := absf(raw)
	if magnitude <= deadzone:
		return 0.0
	var scaled := (magnitude - deadzone) / (1.0 - deadzone)
	return signf(raw) * scaled * (0.65 + 0.35 * scaled)


func _physics_process(delta: float) -> void:
	var pedal: float = Input.get_axis("pedal_back", "pedal_forward") if controls_enabled else 0.0
	var steer: float = Input.get_axis("steer_left", "steer_right") if controls_enabled else 0.0
	var braking: bool = Input.is_action_pressed("brake") or not controls_enabled
	var brake_strength := 1.0 if braking else 0.0
	if controls_enabled:
		# Analogue stick/triggers (MUD-160), combined by strongest input so
		# keyboard behaviour is exactly as before when no pad is touched.
		var stick := shape_analogue(Input.get_joy_axis(0, JOY_AXIS_LEFT_X))
		if absf(stick) > absf(steer):
			steer = stick
		var trigger := shape_analogue(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT), 0.08)
		if trigger > pedal:
			pedal = trigger
		var brake_trigger := shape_analogue(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT), 0.08)
		if brake_trigger > 0.02:
			braking = true
			brake_strength = maxf(brake_strength if Input.is_action_pressed("brake") else 0.0,
				brake_trigger)

	if pedal > 0.0:
		speed += accel * pedal * delta
	elif pedal < 0.0:
		speed += accel * pedal * 0.6 * delta  # reversing is slow
	elif braking:
		speed = move_toward(speed, 0.0, brake_decel * brake_strength * delta)
	else:
		speed = move_toward(speed, 0.0, coast_decel * delta)

	_apply_slope(delta)

	var top: float = downhill_cap()
	if speed > top:
		# Ease back to the cap when the hill ends; never a hard clamp pop.
		speed = move_toward(speed, top, 2.5 * delta)
	speed = clampf(speed, -reverse_speed, max_speed * speed_multiplier + downhill_bonus)
	# Freewheel tick while coasting downhill fast, faster as you roll.
	_tick_timer -= delta
	if _downhill_factor > 0.25 and pedal <= 0.0 and speed > 6.0 and _tick_timer <= 0.0:
		_tick_timer = clampf(3.2 / speed, 0.12, 0.5)
		freewheel_tick.emit()

	# No steering while you're stopped on open ground, otherwise the bike pivots
	# like a turret. Once you're rolling, even slowly, the wheel bites.
	# Pressed into a wall is the exception. Bonking a cottage scrubs speed to
	# zero, and with no steering at zero you can never peel off the door.
	var steer_scale := 0.0
	# Crawl only while actually pedalling off the wall (e89277c): A/D alone
	# must not drive the bike, and Space must still be able to stop it.
	var jammed := is_on_wall() and absf(steer) > 0.1 and absf(pedal) > 0.0 and not braking
	if jammed:
		steer_scale = maxf(low_speed_turn, clampf(absf(speed) / turn_full_lock_speed, 0.0, 1.0))
		if absf(speed) < 2.2:
			speed = 2.2 if pedal > 0.0 else -2.2
	elif absf(speed) > 0.35:
		steer_scale = clampf(absf(speed) / turn_full_lock_speed, low_speed_turn, 1.0)
	var steer_amount: float = steer * deg_to_rad(turn_rate_degrees) * steer_scale * grip_multiplier * delta
	rotate_y(-steer_amount)
	var speed_ratio := clampf(speed / maxf(max_speed, 0.1), -1.0, 1.0)
	var visual_delta := clampf(delta, 0.0, 0.05)
	# Frame-rate-independent exponential damping: the same settle time at
	# 30, 60 or 144 fps, with no spring overshoot.
	var lean_target := steer * clampf(absf(speed) / 6.0, 0.0, 1.0)
	_steer_visual = lerpf(_steer_visual, lean_target, 1.0 - exp(-7.5 * visual_delta))
	_lean = lerpf(_lean, -_steer_visual * deg_to_rad(lean_degrees),
		1.0 - exp(-8.5 * visual_delta))
	var pitch_target := clampf(-pedal * 0.035 + (0.075 if braking and absf(speed) > 2.0 else 0.0), -0.05, 0.09)
	_pitch = lerpf(_pitch, pitch_target, 1.0 - exp(-6.0 * visual_delta))
	_distance += absf(speed) * visual_delta
	var bump := sin(_distance * 2.35) * 0.012 * clampf(absf(speed) / max_speed, 0.0, 1.0)
	if is_on_floor():
		bump += sin(_distance * 5.1) * 0.006 * clampf(absf(speed) / max_speed, 0.0, 1.0)
	_suspension = lerpf(_suspension, bump, 1.0 - exp(-13.0 * visual_delta))
	_wobble = move_toward(_wobble, 0.0, visual_delta * 1.6)
	_bike_body.rotation.z = _lean + sin(_elapsed_bell() * 14.0) * 0.09 * _wobble
	_bike_body.rotation.x = _pitch
	_bike_body.position.y = _suspension
	if _front_assembly:
		_front_assembly.rotation.y = lerpf(_front_assembly.rotation.y,
			-steer * deg_to_rad(24.0) * clampf(1.15 - absf(speed_ratio) * 0.45, 0.55, 1.0),
			1.0 - exp(-10.0 * visual_delta))
	if _basket:
		_basket.position.y = -0.13 + sin(_distance * 3.1) * 0.018 * clampf(absf(speed) / 5.0, 0.0, 1.0)
		_basket.rotation.z = sin(_distance * 2.2) * 0.025 * clampf(absf(speed) / 6.0, 0.0, 1.0) \
			+ sin(_distance * 7.0) * 0.05 * mail_wobble * clampf(absf(speed) / 5.0, 0.0, 1.0)
	if _rider:
		var effort := clampf(absf(pedal), 0.0, 1.0) * clampf(absf(speed) / 4.0, 0.0, 1.0)
		_rider.position.y = sin(_pedal_angle * 2.0) * 0.018 * effort
		_rider.rotation.z = _lean * 0.16
		_rider.rotation.x = lerpf(_rider.rotation.x, -effort * 0.045,
			1.0 - exp(-5.0 * visual_delta))
	if _scarf_tail:
		var flutter := clampf(absf(speed) / max_speed, 0.0, 1.0)
		_scarf_tail.rotation.x = deg_to_rad(18.0 + flutter * 38.0) + sin(_distance * 4.2) * 0.08 * flutter
		_scarf_tail.rotation.z = sin(_distance * 3.3) * 0.1 * flutter
	_bell_shake = move_toward(_bell_shake, 0.0, visual_delta * 2.8)
	var bell := _front_assembly.get_node_or_null("Bell") as Node3D if _front_assembly else null
	if bell:
		bell.rotation.z = sin(_elapsed_bell() * 55.0) * 0.35 * _bell_shake
	if _headlamp:
		_headlamp.light_energy = lerpf(_headlamp.light_energy, _headlamp_target,
			1.0 - exp(-4.5 * visual_delta))
		if _lamp_cone:
			_lamp_cone.visible = _headlamp.light_energy > 0.04
			var cone_mat := _lamp_cone.material_override as StandardMaterial3D
			if cone_mat:
				cone_mat.albedo_color.a = 0.075 * clampf(_headlamp.light_energy / 2.6, 0.0, 1.0)
	if _dust:
		_dust.emitting = is_on_floor() and ((braking and absf(speed) > 3.0) or absf(speed) > 11.5)

	var spin: float = (speed / WHEEL_RADIUS) * delta
	for hub in _wheel_hubs:
		hub.rotate_x(-spin)
	# Cadence follows effort: pedalling drives the legs, coasting lets them
	# settle level instead of windmilling at wheel speed.
	var cadence := 0.0
	if pedal > 0.05:
		cadence = clampf(2.2 + absf(speed) * 0.72, 2.2, 10.5)
	elif absf(speed) > 0.5 and not braking:
		cadence = clampf(absf(speed) * 0.22, 0.0, 2.4)
	_pedal_angle += cadence * delta * signf(speed if absf(speed) > 0.1 else 1.0)
	var leg_amount := clampf(cadence / 5.0, 0.0, 1.0)
	if _leg_left:
		_leg_left.rotation.x = lerpf(_leg_left.rotation.x,
			sin(_pedal_angle) * 0.55 * leg_amount, 1.0 - exp(-12.0 * visual_delta))
	if _leg_right:
		_leg_right.rotation.x = lerpf(_leg_right.rotation.x,
			sin(_pedal_angle + PI) * 0.55 * leg_amount, 1.0 - exp(-12.0 * visual_delta))
	for i in _cranks.size():
		_cranks[i].rotation.x = _pedal_angle + float(i) * PI

	if not is_on_floor():
		velocity.y -= 20.0 * delta
		_was_airborne = true
	else:
		if _was_airborne:
			_land()
		# A little downward speed keeps the wheels stuck to the hill.
		velocity.y = -1.5
	_squash = move_toward(_squash, 0.0, delta * 5.0)
	if _bike_body:
		_bike_body.scale = Vector3(1.0 + 0.08 * _squash, 1.0 - 0.18 * _squash,
			1.0 + 0.08 * _squash)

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
		_downhill_factor = move_toward(_downhill_factor, 0.0, delta * 1.5)
		return
	# The floor normal leans towards the downhill side.
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.001:
		return
	var going_down: float = forward.normalized().dot(tilt.normalized())
	_downhill_factor = clampf(going_down, 0.0, 1.0) * clampf(tilt.length() / 0.2, 0.0, 1.0)
	# Uphill drag is gentler than downhill push: effortful, never a stall.
	var pull := slope_pull if going_down > 0.0 else slope_pull * 0.5
	speed += going_down * pull * tilt.length() * delta


func collision_response(head_on: float, impact_speed: float) -> Dictionary:
	# Pure helper (autotested): how a hit of this angle/speed should feel.
	# head_on 1 = square into the wall, 0 = brushing past it.
	var bounce := clampf(impact_speed * 0.18 * head_on, 0.0, 2.2)
	var kept := clampf(1.0 - head_on * 0.85, 0.1, 1.0)
	return {"bounce": bounce, "kept_fraction": kept,
		"wobble": clampf(impact_speed / 10.0, 0.0, 1.0) * head_on}


func _scrub_speed_on_wall(delta: float) -> void:
	_bonk_cooldown = maxf(0.0, _bonk_cooldown - delta)
	if not is_on_wall():
		return
	var horiz := Vector2(velocity.x, velocity.z).length()
	if horiz >= absf(speed) * 0.7:
		return
	# How square was the hit? Compare wall normal with travel direction.
	var head_on := 0.5
	var forward := -global_transform.basis.z
	forward.y = 0.0
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal()
		normal.y = 0.0
		if normal.length() > 0.1 and forward.length() > 0.1:
			head_on = maxf(head_on, clampf(-forward.normalized().dot(normal.normalized()), 0.0, 1.0))
	var impact := absf(speed)
	if impact > 3.0 and head_on > 0.45 and _bonk_cooldown <= 0.0:
		# Soft bonk: small capped bounce-back, wobble, sound. No launch:
		# bounce is horizontal-only and capped well below riding speed.
		var response := collision_response(head_on, impact)
		speed = -float(response["bounce"]) * signf(speed if speed != 0.0 else 1.0)
		_wobble = float(response["wobble"])
		_bonk_cooldown = 0.6
		bonk_count += 1
		bonked.emit(clampf(impact / maxf(max_speed, 0.1), 0.0, 1.0))
	else:
		# Glancing scrape: bleed speed in proportion to how square it is,
		# so brushing a fence keeps most of your momentum.
		speed = move_toward(speed, 0.0, wall_scrub * (0.25 + 0.75 * head_on) * delta)


func _update_camera(delta: float) -> void:
	if _cam_rig == null or _camera == null:
		return
	# The rig is parented to the bike, so a turn just swung the camera with us.
	# Undo that swing, then ease back to straight-behind. No spring overshoot,
	# which is what reads as camera jitter.
	var yaw_delta := wrapf(rotation.y - _prev_yaw, -PI, PI)
	_prev_yaw = rotation.y
	_cam_rig.rotation.y = wrapf(_cam_rig.rotation.y - yaw_delta, -PI, PI)
	var follow := 1.0 - exp(-camera_follow_sharpness * clampf(delta, 0.0, 0.05))
	var steer := Input.get_axis("steer_left", "steer_right") if controls_enabled else 0.0
	var look_ahead := -steer * deg_to_rad(4.5) * clampf(absf(speed) / max_speed, 0.0, 1.0)
	if reduce_motion:
		look_ahead = 0.0  # #263: no speed/steer camera swing either
	# Right stick orbits too (axes 2/3), with a small deadzone.
	if controls_enabled:
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.18:
			apply_camera_look(stick * delta * 140.0)
	_cam_idle += delta
	if _cam_idle > 1.5:
		# Drift back behind the bike after ~1.5 s of no looking around.
		var recentre := 1.0 - exp(-2.2 * clampf(delta, 0.0, 0.05))
		_cam_orbit_yaw = lerp_angle(_cam_orbit_yaw, 0.0, recentre)
		_cam_orbit_pitch = lerpf(_cam_orbit_pitch, 0.0, recentre)
	_cam_rig.rotation.y = lerp_angle(_cam_rig.rotation.y,
		look_ahead + _cam_orbit_yaw, follow)
	_apply_camera_pose(follow, delta)


func _apply_camera_pose(blend: float, delta: float = 1.0 / 60.0) -> void:
	var t := clampf(absf(speed) / maxf(max_speed, 0.1), 0.0, 1.0)
	# Smoothstep: FOV and pullback ease in, they don't pop at the first pedal.
	# Reduce motion (#263) calms all of it: FOV, pullback and look-ahead
	# stay at their standstill values however fast you ride.
	var speed_feel := 0.0 if reduce_motion else t * t * (3.0 - 2.0 * t)
	var dist := lerpf(camera_distance, camera_distance_at_speed, speed_feel)
	var height := lerpf(camera_height, camera_height_at_speed, speed_feel)
	var target := Vector3(0.0, height, dist)
	# Orbit pitch raises/lowers the camera; clamped so it never goes
	# under the ground (target.y floor) or over the top.
	target.y = maxf(0.65, height + sin(_cam_orbit_pitch) * dist)
	target.z = dist * cos(_cam_orbit_pitch)
	if wind_amount > 0.0 and not reduce_motion:
		# Tiny high-frequency wobble, only flat-out. Cosy, not an earthquake.
		var tsec := float(Engine.get_physics_frames()) / 60.0
		target.x += sin(tsec * 31.0) * 0.02 * wind_amount
		target.y += cos(tsec * 37.0) * 0.015 * wind_amount
	# Camera collision: pull in rather than clipping through a cottage wall.
	# Problem spots found sweeping the village geometry (MUD-158): the post
	# office south wall, cottage corners on the east lane, garden-gate posts,
	# tree trunks by the green, and the hill shoulders. A single centre ray
	# missed corner clips, so clearance is now the worst of five rays
	# (centre + up/down/left/right offsets, like a fat camera sphere).
	if is_inside_tree() and _cam_rig:
		var desired: Vector3 = _cam_rig.to_global(target)
		var origin := global_position + Vector3(0, 1.45, 0)
		var wanted_frac := camera_clearance_frac(origin, desired)
		# Pull in fast, drift back out gently: no collision pop either way.
		var collision_rate := 20.0 if wanted_frac < _camera_collision_frac else 3.2
		_camera_collision_frac = lerpf(_camera_collision_frac, wanted_frac,
			1.0 - exp(-collision_rate * clampf(delta, 0.0, 0.05)))
		target.z *= _camera_collision_frac * (0.88 if _camera_collision_frac < 0.99 else 1.0)
		# Lift a little when squeezed, so we look over fences, not into them.
		target.y = lerpf(1.9, height, _camera_collision_frac)
	if blend >= 1.0:
		_camera.position = target
		_camera.fov = lerpf(camera_fov, camera_fov_at_speed, speed_feel)
		_camera_look = Vector3(0, 1.15, 0)
	else:
		var pos_blend := 1.0 - exp(-7.0 * clampf(delta, 0.0, 0.05))
		_camera.position = _camera.position.lerp(target, pos_blend)
		_camera.fov = lerpf(_camera.fov, lerpf(camera_fov, camera_fov_at_speed, speed_feel),
			1.0 - exp(-3.4 * clampf(delta, 0.0, 0.05)))
		var desired_look := Vector3(_steer_visual * 0.35, 1.15, -1.2 * speed_feel)
		_camera_look = _camera_look.lerp(desired_look,
			1.0 - exp(-5.0 * clampf(delta, 0.0, 0.05)))
	# Aim from the smoothed pose at a smoothed point ahead of the rider.
	var local_look := _camera_look
	if _cam_rig:
		local_look = _cam_rig.to_local(to_global(_camera_look))
	var direction := local_look - _camera.position
	if direction.length() > 0.05:
		_camera.rotation = Vector3(atan2(direction.y, -direction.z), atan2(-direction.x, -direction.z), 0.0)


func _elapsed_bell() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)


func ring_bell() -> void:
	_bell_shake = 1.0
	bell_rung.emit()


func speed_kmh() -> float:
	# Show the speed you are actually moving, not the speed the pedals are asking for.
	# Bonking a wall then reads as 0 km/h instead of a stuck "50".
	return Vector2(velocity.x, velocity.z).length() * 3.6

# --- F3 feel-tuning overlay (debug only) -------------------------------------
# Sliders write straight into the @export numbers above, so a change is felt
# on the next pedal stroke. Release exports never build the panel at all.

const OVERLAY_FIELDS: Array = [
	["max_speed", "Top speed", 4.0, 24.0],
	["accel", "Accel", 2.0, 16.0],
	["brake_decel", "Brake", 4.0, 28.0],
	["turn_rate_degrees", "Turn rate", 60.0, 280.0],
	["lean_degrees", "Lean", 0.0, 45.0],
	["camera_distance", "Camera distance", 3.0, 10.0],
	["camera_distance_at_speed", "Camera dist @speed", 3.0, 12.0],
	["camera_fov", "Camera FOV", 40.0, 90.0],
	["camera_fov_at_speed", "Camera FOV @speed", 40.0, 100.0],
]


func _build_feel_overlay() -> void:
	if not OS.is_debug_build():
		return
	_overlay = CanvasLayer.new()
	_overlay.name = "FeelOverlay"
	_overlay.layer = 40
	_overlay.visible = false
	add_child(_overlay)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	_overlay.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "Feel tuning (F3)"
	box.add_child(title)
	_overlay_readout = Label.new()
	box.add_child(_overlay_readout)
	for field in OVERLAY_FIELDS:
		var row := HBoxContainer.new()
		box.add_child(row)
		var label := Label.new()
		label.text = field[1]
		label.custom_minimum_size = Vector2(150, 0)
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = field[2]
		slider.max_value = field[3]
		slider.step = 0.1
		slider.custom_minimum_size = Vector2(170, 24)
		slider.set_value_no_signal(float(get(field[0])))
		var prop: String = field[0]
		slider.value_changed.connect(func(v: float) -> void: set(prop, v))
		row.add_child(slider)
		_overlay_sliders[prop] = slider
	var copy_button := Button.new()
	copy_button.text = "Copy values"
	copy_button.pressed.connect(func() -> void:
		var text := feel_values_text()
		print(text)
		DisplayServer.clipboard_set(text))
	box.add_child(copy_button)


func feel_values_text() -> String:
	# Paste-ready lines for scenes/player_bike.tscn / the Inspector.
	var lines: Array[String] = []
	for field in OVERLAY_FIELDS:
		lines.append("%s = %s" % [field[0], str(snappedf(float(get(field[0])), 0.01))])
	return "\n".join(lines)


func toggle_feel_overlay() -> bool:
	if _overlay == null:
		return false
	_overlay.visible = not _overlay.visible
	return _overlay.visible


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_F3:
		toggle_feel_overlay()
	# Hold the right mouse button and drag to look around while riding.
	if controls_enabled and event is InputEventMouseMotion \
			and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_RIGHT:
		apply_camera_look((event as InputEventMouseMotion).relative)


func _update_overlay_readout() -> void:
	if _overlay and _overlay.visible and _overlay_readout:
		_overlay_readout.text = "speed %.1f m/s  lean %.0f deg  steer %.2f\ncamera dist %.1f  fov %.0f" % [
			speed, rad_to_deg(_lean), _steer_visual,
			_camera.position.length() if _camera else 0.0,
			_camera.fov if _camera else 0.0]
func camera_clearance_frac(origin: Vector3, desired: Vector3) -> float:
	# 1 = the whole way to `desired` is clear. Less = a wall is in the way,
	# and the camera should sit that fraction of the way there.
	if not is_inside_tree():
		return 1.0
	var space := get_world_3d().direct_space_state
	var right := global_transform.basis.x * 0.35
	var worst := 1.0
	for offset in [Vector3.ZERO, Vector3(0, 0.35, 0), Vector3(0, -0.3, 0), right, -right]:
		var query := PhysicsRayQueryParameters3D.create(origin + offset, desired + offset)
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var frac := clampf(origin.distance_to(hit["position"]) /
				maxf(origin.distance_to(desired), 0.01), 0.12, 1.0)
			worst = minf(worst, frac)
	return worst
func apply_camera_look(relative: Vector2) -> void:
	# relative is in "pixels-ish" units (mouse motion, or stick scaled).
	_cam_orbit_yaw = wrapf(_cam_orbit_yaw - relative.x * 0.005 * camera_sensitivity, -PI, PI)
	var pitch_delta := relative.y * 0.004 * camera_sensitivity
	if camera_invert_y:
		pitch_delta = -pitch_delta
	_cam_orbit_pitch = clampf(_cam_orbit_pitch + pitch_delta, -0.22, 0.65)
	_cam_idle = 0.0
func launch_hop(strength: float) -> void:
	# Small, safe air time off a bump lip (MUD-165). Floor snap is paused
	# so the bike actually leaves the ground, restored on landing.
	velocity.y = clampf(strength, 1.2, 3.2)
	floor_snap_length = 0.0
	_was_airborne = true
	hop_count += 1
func _land() -> void:
	_was_airborne = false
	_squash = 1.0
	floor_snap_length = floor_snap
func downhill_cap() -> float:
	# Normal top speed on the flat; gravity may add up to downhill_bonus.
	return max_speed * speed_multiplier + downhill_bonus * _downhill_factor
# --- speed sensation: wind streaks -------------------------------------------
func speed_wind_amount() -> float:
	# 0 until ~70% of top speed, then ramps to 1 flat-out.
	var ratio := clampf(absf(speed) / maxf(max_speed, 0.1), 0.0, 1.0)
	return clampf((ratio - 0.7) / 0.3, 0.0, 1.0)
func _build_wind_streaks() -> void:
	_wind_streaks = CanvasLayer.new()
	_wind_streaks.name = "WindStreaks"
	_wind_streaks.layer = 5
	add_child(_wind_streaks)
	# Faint streaks hugging the left/right screen edges, streaming past.
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in 14:
		var line := ColorRect.new()
		line.color = Color(1, 1, 1, 0)
		line.size = Vector2(rng.randf_range(50.0, 130.0), 2.0)
		line.set_meta("side", -1.0 if i % 2 == 0 else 1.0)
		line.set_meta("y_frac", rng.randf())
		line.set_meta("phase", rng.randf())
		_wind_streaks.add_child(line)
		_streak_lines.append(line)
func _process(delta: float) -> void:
	_update_overlay_readout()
	wind_amount = speed_wind_amount()
	if reduce_motion:
		wind_amount = 0.0
	var view := get_viewport().get_visible_rect().size
	var tsec := float(Time.get_ticks_msec()) / 1000.0
	for line in _streak_lines:
		var side := float(line.get_meta("side"))
		var cycle := fmod(tsec * (0.7 + wind_amount) + float(line.get_meta("phase")), 1.0)
		var edge_x := 10.0 if side < 0.0 else view.x - 10.0 - line.size.x
		line.position = Vector2(edge_x + side * cycle * 26.0,
			float(line.get_meta("y_frac")) * view.y)
		line.color.a = wind_amount * 0.16 * sin(PI * cycle)
