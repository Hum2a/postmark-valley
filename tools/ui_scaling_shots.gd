# UI scaling shots (#72) — one HUD screenshot at whatever --resolution
# Godot was launched with, so the four checked aspect ratios can be
# compared. Example:
#   xvfb-run godot --path . --resolution 1280x800 \
#     res://tools/ui_scaling_shots.tscn -- --out=/tmp/deck.png
extends Node3D

var _out: String = "/tmp/ui-scaling.png"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main: Node = scene.instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	if main.has_method("start_game"):
		main.call("start_game")
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(_out)
	print("UI SHOT ", _out, " err=", err, " size=", img.get_size())
	get_tree().quit(0 if err == OK else 1)
