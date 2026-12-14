# Standalone test entry point; no production scene wiring.
extends SceneTree

const ORIGIN := Vector3(40, 0.4, 40)
const LEG_FRAMES := 180
var game
var duration_ms := 0
var started := 0
var frame := 0
var legs := 0

func _initialize() -> void:
	call_deferred("_begin")

func _begin() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_valid_int() or args[0].to_int() < 12:
		push_error("Ride soak requires a duration of at least 12 seconds")
		quit(2)
		return
	duration_ms = args[0].to_int() * 1000
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.sorting_done_today = true
	game.start_game()
	game.season_manager.set_season(game.SeasonManagerScript.Season.SUMMER)
	_reset_leg()
	started = Time.get_ticks_msec()
	physics_frame.connect(_ride)

func _reset_leg() -> void:
	Input.action_release("pedal_forward")
	Input.action_release("steer_right")
	game._teleport_bike(ORIGIN)
	game.bike.rotation = Vector3.ZERO
	game.bike.speed = 0.0
	game.bike.velocity = Vector3.ZERO
	game.bike.snap_camera_behind()
	frame = 0

func _ride() -> void:
	frame += 1
	if frame == 30:
		Input.action_press("pedal_forward")
	if frame == 75:
		Input.action_press("steer_right", 0.4)
	if frame >= LEG_FRAMES:
		var offset: Vector3 = game.bike.global_position - ORIGIN
		if Vector2(offset.x, offset.z).length() < 2.0:
			push_error("Soak route did not move at least two metres")
			quit(1)
			return
		legs += 1
		_reset_leg()
	if Time.get_ticks_msec() - started >= duration_ms:
		Input.action_release("pedal_forward")
		Input.action_release("steer_right")
		print("SOAK PASS: %d completed riding legs" % legs)
		quit(0 if legs > 0 else 1)
