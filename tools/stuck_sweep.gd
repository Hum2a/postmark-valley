# Headless probe: sample the real bike and collision geometry, not a simulated rider.
extends Node3D

const GAME := preload("res://scenes/main.tscn")
const SEASONS := ["spring", "summer", "autumn", "winter"]
# The playable map is enclosed by hedges at ±60 m.
const EDGE := 56
const STEP := 8
const ESCAPE_METRES := 2.0
const SPAWN_TOLERANCE := 0.75
const HEADINGS := [0.0, 90.0, 180.0, 270.0, 45.0, 135.0, 225.0, 315.0]

var _game: Node3D
var _bike: CharacterBody3D
var _ticks: int


func _ready() -> void:
	if "--stuck-sweep" not in OS.get_cmdline_user_args() or DisplayServer.get_name() != "headless":
		push_error("Run this scene with --headless and -- --stuck-sweep.")
		get_tree().quit(2)
		return
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	_ticks = Engine.physics_ticks_per_second
	_game = GAME.instantiate()
	add_child(_game)
	_bike = _game.get("bike")
	_game.get("day_cycle").set("paused", true)
	_bike.set("controls_enabled", true)
	await _sweep()


func _sweep() -> void:
	print("STUCK_SWEEP CSV season,x,z,result,best_metres")
	var totals := {"escaped": 0, "invalid_spawn": 0, "stuck": 0}
	for season in SEASONS.size():
		_game.get("season_manager").call("set_season", season)
		for x in range(-EDGE, EDGE + 1, STEP):
			for z in range(-EDGE, EDGE + 1, STEP):
				var best := await _try_cell(Vector3(x, 0.0, z))
				var result := "escaped" if best >= ESCAPE_METRES else ("invalid_spawn" if best < 0.0 else "stuck")
				totals[result] += 1
				if result != "escaped":
					print("STUCK_SWEEP CSV %s,%d,%d,%s,%.3f" % [SEASONS[season], x, z, result, maxf(best, 0.0)])
	Input.action_release("pedal_forward")
	print("STUCK_SWEEP DONE escaped=%d invalid_spawn=%d stuck=%d" % [
		totals["escaped"], totals["invalid_spawn"], totals["stuck"],
	])
	get_tree().quit(1 if totals["stuck"] else 0)


func _try_cell(position: Vector3) -> float:
	var best := -1.0
	for heading in HEADINGS:
		_bike.rotation = Vector3(0.0, deg_to_rad(heading), 0.0)
		_game.call("_teleport_bike", position)
		var settled := false
		for tick in _ticks:
			await get_tree().physics_frame
			if tick > 0 and _bike.is_on_floor() and _bike.get_real_velocity().length() < 0.15:
				settled = true
				break
		if not settled or _xz(_bike.global_position).distance_to(_xz(position)) > SPAWN_TOLERANCE:
			continue
		# A rooftop or an enclosed collider pushed above riding height is not a valid spawn.
		if _bike.global_position.y > 1.0:
			continue
		var start := _xz(_bike.global_position)
		best = maxf(best, 0.0)
		Input.action_press("pedal_forward")
		for _tick in ceili(1.5 * _ticks):
			await get_tree().physics_frame
			best = maxf(best, start.distance_to(_xz(_bike.global_position)))
			if best >= ESCAPE_METRES:
				break
		Input.action_release("pedal_forward")
		if best >= ESCAPE_METRES:
			break
	return best


func _xz(position: Vector3) -> Vector2:
	return Vector2(position.x, position.z)
