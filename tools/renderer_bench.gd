# Renderer bench (#76) — same viewpoint, whichever renderer Godot was
# launched with, prints average FPS over 180 frames and saves a shot.
#   godot --path . --rendering-method gl_compatibility \
#     res://tools/renderer_bench.tscn -- --out=/tmp/compat.png
#   godot --path . --rendering-method forward_plus \
#     res://tools/renderer_bench.tscn -- --out=/tmp/forward.png
# NOTE: numbers from a software renderer (Xvfb/llvmpipe) only prove the
# scene renders; judge real FPS on a real GPU.
extends Node3D

var _out: String = "/tmp/renderer-bench.png"


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main: Node = scene.instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	if main.has_method("start_game"):
		main.call("start_game")
	var frames := 60
	var start := Time.get_ticks_msec()
	for i in frames:
		await RenderingServer.frame_post_draw
	var elapsed := float(Time.get_ticks_msec() - start) / 1000.0
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_out)
	print("RENDERER BENCH method=", RenderingServer.get_current_rendering_method(),
		" driver=", RenderingServer.get_current_rendering_driver_name(),
		" avg_fps=%.1f" % (frames / maxf(elapsed, 0.001)),
		" size=", img.get_size(), " out=", _out)
	get_tree().quit(0)
