# Benchmarks the real game scene without changing gameplay, assets or project settings.
# Pass --quality=Low|Medium|High (default Medium) to measure a graphics
# preset (#330); it applies at runtime only and never rewrites the
# player's saved settings.
extends Node3D

const QualityPresetsScript := preload("res://scripts/quality_presets.gd")

const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const SPOTS := [
	["Post office", Vector3(2.5, 0.0, -11.0), 200.0, Vector3(9.0, 4.5, -4.0), Vector3(0.0, 2.0, -16.0)],
	["Cottage lane", Vector3(-17.0, 0.0, 6.0), 160.0, Vector3(-11.0, 4.0, 1.0), Vector3(-20.0, 1.8, 10.0)],
	["Riverside path", Vector3(-22.0, 0.0, 16.0), 180.0, Vector3(-16.0, 7.0, 24.0), Vector3(-28.0, 0.5, 4.0)],
]
const SAMPLE_SECONDS := 3.0
const WARMUP_USEC := 1500000
const MICROSECONDS_PER_SECOND := 1000000.0
const BYTES_PER_MIB := 1048576.0

var _game: Node3D
var _view: Camera3D
var _quality: String = QualityPresetsScript.DEFAULT_NAME


func _ready() -> void:
	if "--benchmark" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		push_error("Run the performance scene with -- --benchmark and a real desktop display (not --headless).")
		get_tree().quit(2)
		return
	# Do this before instantiating the real game, and leave the volume preference alone.
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			_quality = QualityPresetsScript.normalized(
				arg.trim_prefix("--quality=").capitalize())
	_game = preload("res://scenes/main.tscn").instantiate()
	add_child(_game)
	# Override whatever preset the profile saved; apply_quality() does
	# not persist, so the player's choice survives the benchmark.
	_game.call("apply_quality", _quality)
	_view = Camera3D.new()
	_view.fov = 60.0
	add_child(_view)
	_run()


func _run() -> void:
	_game.call("start_game")
	var clock: Node = _game.get("day_cycle")
	clock.set("paused", true)
	clock.set("time_of_day", 12.0)
	var bike: Node3D = _game.get("bike")
	bike.set("controls_enabled", false)
	var manager: Node = _game.get("season_manager")
	await RenderingServer.frame_post_draw
	var preset: Dictionary = QualityPresetsScript.preset_for(_quality)
	print("BENCHMARK META engine=%s os=%s cpu=%s gpu=%s graphics_api=%s renderer=%s window_size=%s viewport_rect_size=%s vsync=%s fps_cap=%d sample_seconds=%.1f warmup_seconds=%.1f quality=%s shadow_atlas=%d msaa=%d render_scale=%.2f particle_ratio=%.2f grass=%s glow=%s shadow_distance=%.0f" % [
		Engine.get_version_info()["string"], OS.get_name(), OS.get_processor_name(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(),
		RenderingServer.get_current_rendering_method(), DisplayServer.window_get_size(),
		get_viewport().get_visible_rect().size,
		DisplayServer.window_get_vsync_mode(), Engine.max_fps, SAMPLE_SECONDS,
		WARMUP_USEC / MICROSECONDS_PER_SECOND, _quality,
		int(preset["shadow_atlas"]), int(preset["msaa"]),
		float(preset["render_scale"]), float(preset["particle_ratio"]),
		str(bool(preset["grass"])), str(bool(preset["glow"])),
		float(preset["shadow_distance"]),
	])
	print("BENCHMARK CSV season,spot,frames,fps,mean_ms,p95_ms,mean_draw_calls,peak_static_mib,peak_video_mib")
	for season in SEASONS.size():
		manager.call("set_season", season)
		for spot in SPOTS:
			bike.global_position = spot[1] + Vector3(0.0, 0.4, 0.0)
			bike.rotation.y = deg_to_rad(spot[2])
			bike.set("speed", 0.0)
			bike.set("velocity", Vector3.ZERO)
			bike.call("snap_camera_behind")
			_view.global_position = spot[3]
			_view.look_at(spot[4], Vector3.UP)
			_view.make_current()
			if not await _measure(SEASONS[season], spot[0]):
				get_tree().quit(2)
				return
	_game.queue_free()
	# Let the game and its deferred rendering resources be cleaned up before exiting.
	await get_tree().process_frame
	await get_tree().process_frame
	print("BENCHMARK DONE (12 views)")
	get_tree().quit()


func _measure(season: String, spot: String) -> bool:
	var warmup_end := Time.get_ticks_usec() + WARMUP_USEC
	while Time.get_ticks_usec() < warmup_end:
		await RenderingServer.frame_post_draw

	var intervals := PackedFloat64Array()
	var draws := 0
	var peak_static := 0.0
	var peak_video := 0
	var start := Time.get_ticks_usec()
	var previous := start
	var now := start
	while now - start < SAMPLE_SECONDS * MICROSECONDS_PER_SECOND:
		await RenderingServer.frame_post_draw
		now = Time.get_ticks_usec()
		intervals.append((now - previous) / 1000.0)
		previous = now
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		peak_static = maxf(peak_static, Performance.get_monitor(Performance.MEMORY_STATIC))
		peak_video = maxi(peak_video, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))

	var frames := intervals.size()
	if frames < 2 or draws == 0:
		push_error("No usable rendered frames for %s, %s." % [season, spot])
		return false
	var elapsed_ms := (now - start) / 1000.0
	intervals.sort()
	var p95 := intervals[ceili(frames * 0.95) - 1]
	print("BENCHMARK CSV %s,%s,%d,%.2f,%.2f,%.2f,%.1f,%s,%s" % [
		season, spot, frames, frames * 1000.0 / elapsed_ms, elapsed_ms / frames, p95,
		float(draws) / frames, _memory_words(peak_static), _memory_words(float(peak_video)),
	])
	return true


func _memory_words(bytes: float) -> String:
	return "%.2f" % (bytes / BYTES_PER_MIB) if bytes > 0 else "n/a"
