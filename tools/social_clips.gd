# Social clips frame capture (#123) — renders short loops as PNG frames
# for tools/make_social_clips.py to turn into GIF + MP4.
#   xvfb-run godot --path . --resolution 960x540 \
#     res://tools/social_clips.tscn -- --out=/tmp/clips
# Scenes: village orbit (bike breeze backdrop), season change on the
# green, bell wave close-up. HUD hidden for clean loops.
extends Node3D

const FRAMES: int = 36  # 3 seconds at 12 fps in the GIF

var _main: Node
var _cam: Camera3D
var _out: String = "/tmp/postmark-clips"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	add_child(_main)
	_cam = Camera3D.new()
	_cam.fov = 58.0
	add_child(_cam)
	_run()


func _frame(clip: String, index: int) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var dir := _out.path_join(clip)
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join("frame_%03d.png" % index))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _season(index: int) -> void:
	_main.get("season_manager").call("set_season", index)


func _run() -> void:
	await _wait(1.2)
	_main.call("start_game")
	_main.call("set_hud_hidden", true)
	await _wait(0.4)
	# 1) Village orbit — slow circle over the green, summer.
	_season(1)
	_main.get("day_cycle").set("time_of_day", 10.0)
	for i in FRAMES:
		var angle := TAU * float(i) / float(FRAMES)
		_cam.global_position = Vector3(cos(angle) * 34.0, 16.0,
			sin(angle) * 34.0)
		_cam.look_at(Vector3(0, 2, -4), Vector3.UP)
		_cam.current = true
		await _wait(0.12)
		await _frame("village_orbit", i)
	# 2) Season change — fixed framing, seasons turn every 9 frames.
	_cam.global_position = Vector3(26, 14, 34)
	_cam.look_at(Vector3(-4, 1, -6), Vector3.UP)
	_cam.current = true
	for i in FRAMES:
		_season((i / 9) % 4)
		await _wait(0.25)
		await _frame("season_change", i)
	# 3) Bell wave — Mabel on the green, bike beside her, bell rings.
	_season(0)
	_main.get("day_cycle").set("time_of_day", 9.5)
	var bike: Node3D = _main.get("bike")
	bike.global_position = Vector3(-1.5, 0.4, 4.5)
	bike.rotation = Vector3(0, deg_to_rad(140.0), 0)
	_cam.global_position = Vector3(4.5, 3.0, 10.5)
	_cam.look_at(Vector3(-3, 1.2, 2), Vector3.UP)
	_cam.current = true
	for i in FRAMES:
		if i % 12 == 0 and bike.has_method("ring_bell"):
			bike.call("ring_bell")
		await _wait(0.12)
		await _frame("bell_wave", i)
	print("CLIPS DONE -> ", _out)
	get_tree().quit(0)
