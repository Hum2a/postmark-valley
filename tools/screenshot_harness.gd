# Screenshot harness — renders the real game and saves PNG viewpoints.
# Run under a virtual display, e.g.:
#   xvfb-run godot --path . res://tools/screenshot_harness.tscn -- --shots=/tmp/shots
# It only drives the public game state (season, clock, bike position);
# the game itself is untouched, so before/after sets are comparable.
extends Node3D

var _main: Node
var _cam: Camera3D
var _out: String = "/tmp/postmark-shots"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(_out)
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	add_child(_main)
	_cam = Camera3D.new()
	_cam.fov = 60.0
	add_child(_cam)
	_run()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _out.path_join(file_name)
	var err := img.save_png(path)
	print("SHOT ", path, " err=", err, " size=", img.get_size())


func _view(pos: Vector3, look: Vector3) -> void:
	_cam.global_position = pos
	_cam.look_at(look, Vector3.UP)
	_cam.current = true


func _bike_to(pos: Vector3, yaw_deg: float) -> void:
	var bike: Node3D = _main.get("bike")
	if bike:
		bike.global_position = pos + Vector3(0, 0.4, 0)
		bike.rotation = Vector3(0, deg_to_rad(yaw_deg), 0)
		bike.set("speed", 0.0)
		bike.set("velocity", Vector3.ZERO)
		if bike.has_method("snap_camera_behind"):
			bike.call("snap_camera_behind")


func _season(index: int) -> void:
	var sm: Node = _main.get("season_manager")
	if sm and sm.has_method("set_season"):
		sm.call("set_season", index)


func _time(hour: float) -> void:
	var dc: Node = _main.get("day_cycle")
	if dc:
		dc.set("time_of_day", hour)


func _run() -> void:
	await _wait(1.2)
	# If the game has a title screen, start the round for scenic shots.
	# The spawn shot below is taken first either way in newer builds:
	# title first, then start. Older builds have no title/start_game.
	if _main.has_method("start_game"):
		await _shot("00_title.png")
		_main.call("start_game")
		await _wait(0.6)
	# 01: exactly what the player sees at spawn (bike camera).
	_bike_to(Vector3(0, 0, -8.5), 0.0)
	_season(0)
	_time(9.5)
	await _wait(0.5)
	await _shot("01_spawn.png")
	# 02: village overview.
	_view(Vector3(38, 34, 48), Vector3(-2, 0, -2))
	await _wait(0.4)
	await _shot("02_village_overview.png")
	# 03: post office front with the bike.
	_bike_to(Vector3(2.5, 0, -11), 200.0)
	_view(Vector3(9, 4.5, -4), Vector3(0, 2, -16))
	await _wait(0.4)
	await _shot("03_post_office.png")
	# 04: cottage A delivery point.
	_bike_to(Vector3(-17, 0, 6), 160.0)
	_view(Vector3(-11, 4, 1), Vector3(-20, 1.8, 10))
	await _wait(0.4)
	await _shot("04_cottage_a.png")
	# 05: Mabel on the green.
	_bike_to(Vector3(-1.5, 0, 4.5), 140.0)
	_view(Vector3(3.5, 3.2, 8.5), Vector3(-4, 1.2, 2))
	await _wait(0.4)
	await _shot("05_mabel_green.png")
	# 06: spring flood on the riverside path.
	_season(0)
	_bike_to(Vector3(-22, 0, 16), 180.0)
	_view(Vector3(-16, 7, 24), Vector3(-28, 0.5, 4))
	await _wait(0.4)
	await _shot("06_riverside_spring_flood.png")
	# 07: winter pond shortcut.
	_season(3)
	_bike_to(Vector3(17, 0, -17), 135.0)
	_view(Vector3(12, 7, -10), Vector3(25, 0.5, -25))
	await _wait(0.4)
	await _shot("07_pond_winter.png")
	# 08: hill in summer.
	_season(1)
	_bike_to(Vector3(-18, 0, -14), 0.0)
	_view(Vector3(-4, 6, -6), Vector3(-19, 2.5, -32))
	await _wait(0.4)
	await _shot("08_hill_summer.png")
	# 09: autumn village.
	_season(2)
	_time(16.5)
	_view(Vector3(30, 20, 38), Vector3(-4, 0, -4))
	await _wait(0.4)
	await _shot("09_village_autumn.png")
	# 10: night.
	_season(1)
	_time(21.0)
	_bike_to(Vector3(0, 0, -6), 180.0)
	_view(Vector3(10, 5, 4), Vector3(-2, 1.5, -10))
	await _wait(0.4)
	await _shot("10_village_night.png")
	print("SHOTS DONE -> ", _out)
	get_tree().quit(0)
