# DisplayHandling — alt-tab, minimise, multi-monitor manners (#82).
# Pure helpers here; main.gd wires the window notifications:
# focus loss auto-pauses (setting, on by default) and silences audio so
# alt-tabbing never blasts, and the window's monitor/position/size are
# remembered and restored inside the visible screen area.
extends RefCounted


static func defaults() -> Dictionary:
	return {"auto_pause_on_focus_loss": true, "remember_window": true}


static func merged(saved: Variant) -> Dictionary:
	var out := defaults()
	if typeof(saved) == TYPE_DICTIONARY:
		for key in out:
			if saved.has(key):
				out[key] = bool(saved[key])
	return out


static func clamp_position(position: Vector2i, size: Vector2i,
		screen_rect: Rect2i) -> Vector2i:
	# Keep at least the title bar reachable: clamp so the window overlaps
	# the screen by a sane amount even if a monitor was unplugged.
	var min_pos := screen_rect.position - Vector2i(size.x - 120, 0)
	var max_pos := screen_rect.position + screen_rect.size - Vector2i(120, 60)
	return Vector2i(clampi(position.x, min_pos.x, max_pos.x),
		clampi(position.y, screen_rect.position.y, max_pos.y))


static func should_auto_pause(state_playing: bool, dialogue_open: bool,
		option_enabled: bool) -> bool:
	return option_enabled and state_playing and not dialogue_open


static func self_test() -> Array[String]:
	var failures: Array[String] = []
	var clamped := clamp_position(Vector2i(9000, -500), Vector2i(1280, 720),
		Rect2i(0, 0, 1920, 1080))
	if clamped.x > 1920 - 120 or clamped.y < 0:
		failures.append("window position not clamped to screen")
	if not should_auto_pause(true, false, true):
		failures.append("auto-pause should trigger while playing")
	if should_auto_pause(true, false, false) or should_auto_pause(false, false, true):
		failures.append("auto-pause must respect setting and state")
	return failures
