# Test-only: drive the real rider with normal input and sample completed physics ticks.
extends RefCounted

const Bike := preload("res://scripts/bike_controller.gd")
const GRASS := Vector3(47.0, 0.0, 57.0)
const HILL := Vector3(-18.0, 0.0, -16.0)
const NEAR_TOP_SPEED := 12.6  # 90% of the reviewed 14 m/s cap, not today's inspector value.
const STOPPED_SPEED := 0.15

var _game: Node3D
var _bike: Bike
var _tree: SceneTree
var _duration_of_tick: float


func run(game: Node3D) -> Array[Dictionary]:
	_game = game
	_bike = _game.get("bike") as Bike
	_tree = game.get_tree()
	_duration_of_tick = 1.0 / float(Engine.physics_ticks_per_second)
	var results: Array[Dictionary] = []
	results.append(await _acceleration_and_brake())
	results.append(await _turn_circle())
	results.append(await _hill())
	_game.call("_release_ride_actions")
	return results


func _setup(position: Vector3) -> bool:
	_game.call("_release_ride_actions")
	_bike.rotation = Vector3.ZERO  # Face north (-Z).
	_game.call("_teleport_bike", position)
	# Wait for the spawn to settle on the real collision geometry.
	for tick in ceili(2.0 / _duration_of_tick):
		await _tree.physics_frame
		# The first signal can still reflect floor contact before the teleport.
		if tick > 0 and _bike.is_on_floor() and _bike.get_real_velocity().length() < STOPPED_SPEED:
			return true
	return false


func _acceleration_and_brake() -> Dictionary:
	if not await _setup(GRASS):
		return {"error": "bike did not settle on the acceleration lane"}
	var time := await _accelerate()
	if time < 0.0:
		return {"error": "bike did not reach 12.6 m/s on the clear grass lane within 3 s"}
	var start := _horizontal_position()
	var speed := _bike.speed
	Input.action_release("pedal_forward")
	Input.action_press("brake")
	for tick in ceili(2.5 / _duration_of_tick):
		await _tree.physics_frame
		if not _bike.is_on_floor() or _bike.is_on_wall():
			return {"error": "braking test left the clear, flat lane"}
		var velocity := _bike.get_real_velocity()
		if absf(_bike.speed) <= STOPPED_SPEED and Vector2(velocity.x, velocity.z).length() <= STOPPED_SPEED:
			return {
				"acceleration_s": time,
				"brake_start_speed": speed,
				"brake_distance": start.distance_to(_horizontal_position()),
				"brake_time": (tick + 1) * _duration_of_tick,
			}
	return {"error": "bike did not brake to a stop within 2.5 s"}


func _accelerate() -> float:
	Input.action_press("pedal_forward")
	for tick in ceili(3.0 / _duration_of_tick):
		await _tree.physics_frame
		if not _bike.is_on_floor() or _bike.is_on_wall():
			return -1.0
		if _bike.speed >= NEAR_TOP_SPEED:
			return (tick + 1) * _duration_of_tick
	return -1.0


func _turn_circle() -> Dictionary:
	if not await _setup(GRASS) or await _accelerate() < 0.0:
		return {"error": "bike did not reach entry speed for the circle"}
	Input.action_press("steer_right")
	# Use normal pedal input to hold a repeatable pace independently of the speed cap.
	for _tick in ceili(0.4 / _duration_of_tick):
		_pace_circle()
		await _tree.physics_frame
		if not _bike.is_on_floor() or _bike.is_on_wall():
			return {"error": "bike left the clear, flat circle lane during warm-up at %s" % _bike.global_position}
	var start := _horizontal_position()
	var previous_position := start
	var previous_yaw := _bike.rotation.y
	var yaw := 0.0
	var distance := 0.0
	for tick in ceili(4.0 / _duration_of_tick):
		_pace_circle()
		await _tree.physics_frame
		if not _bike.is_on_floor() or _bike.is_on_wall():
			return {"error": "bike left the clear, flat circle lane at %s" % _bike.global_position}
		var position := _horizontal_position()
		distance += previous_position.distance_to(position)
		previous_position = position
		yaw -= wrapf(_bike.rotation.y - previous_yaw, -PI, PI)
		previous_yaw = _bike.rotation.y
		if yaw >= TAU:
			return {
				"turn_radius": distance / yaw,
				"turn_speed": distance / ((tick + 1) * _duration_of_tick),
				"turn_closure": start.distance_to(position),
			}
	return {"error": "bike did not complete one full right turn within 4 s"}


func _pace_circle() -> void:
	if _bike.speed >= 13.9:
		Input.action_release("pedal_forward")
	elif _bike.speed <= 13.65:
		Input.action_press("pedal_forward")


func _hill() -> Dictionary:
	if not await _setup(HILL):
		return {"error": "bike did not settle at the foot of the hill"}
	var start := _bike.global_position
	var peak := start.y
	var low := start.y
	Input.action_press("pedal_forward")
	for _tick in ceili(4.0 / _duration_of_tick):
		await _tree.physics_frame
		# A jump is not a climb: only record elevation reached on the ground.
		if _bike.is_on_floor():
			peak = maxf(peak, _bike.global_position.y)
		low = minf(low, _bike.global_position.y)
	return {
		"hill_rise": peak - start.y,
		"hill_progress": start.z - _bike.global_position.z,
		"hill_low": low,
	}


func _horizontal_position() -> Vector2:
	return Vector2(_bike.global_position.x, _bike.global_position.z)
