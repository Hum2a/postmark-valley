# InputBindings — every rebindable action, its defaults, and save/load of
# the player's own keys and controller buttons (#62).
# Pure InputMap work, no UI: main.gd shows the rows and captures presses.
extends RefCounted

# action -> {label, keys (physical keycodes), joy_buttons, joy_axes [[axis, sign]]}
const ACTIONS: Dictionary = {
	"pedal_forward": {"label": "Pedal forward", "keys": [KEY_W, KEY_UP],
		"joy_buttons": [JOY_BUTTON_DPAD_UP], "joy_axes": [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	"pedal_back": {"label": "Pedal back / reverse", "keys": [KEY_S, KEY_DOWN],
		"joy_buttons": [JOY_BUTTON_B, JOY_BUTTON_DPAD_DOWN], "joy_axes": []},
	"steer_left": {"label": "Steer left", "keys": [KEY_A, KEY_LEFT],
		"joy_buttons": [JOY_BUTTON_DPAD_LEFT], "joy_axes": [[JOY_AXIS_LEFT_X, -1.0]]},
	"steer_right": {"label": "Steer right", "keys": [KEY_D, KEY_RIGHT],
		"joy_buttons": [JOY_BUTTON_DPAD_RIGHT], "joy_axes": [[JOY_AXIS_LEFT_X, 1.0]]},
	"brake": {"label": "Brake", "keys": [KEY_SPACE],
		"joy_buttons": [], "joy_axes": [[JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	"interact": {"label": "Interact / talk", "keys": [KEY_E, KEY_ENTER],
		"joy_buttons": [JOY_BUTTON_A], "joy_axes": []},
	"bell": {"label": "Ring bell", "keys": [KEY_B],
		"joy_buttons": [JOY_BUTTON_X], "joy_axes": []},
	"pause_game": {"label": "Pause", "keys": [KEY_ESCAPE, KEY_P],
		"joy_buttons": [JOY_BUTTON_START], "joy_axes": []},
	"respawn": {"label": "Back to post office", "keys": [KEY_R],
		"joy_buttons": [JOY_BUTTON_Y], "joy_axes": []},
	"mute": {"label": "Mute", "keys": [KEY_M],
		"joy_buttons": [JOY_BUTTON_BACK], "joy_axes": []},
	"hide_hud": {"label": "Hide HUD", "keys": [KEY_H],
		"joy_buttons": [], "joy_axes": []},
	"save_game": {"label": "Quick save", "keys": [KEY_F5],
		"joy_buttons": [], "joy_axes": []},
	"load_game": {"label": "Quick load", "keys": [KEY_F9],
		"joy_buttons": [], "joy_axes": []},
	"open_map": {"label": "Open map", "keys": [KEY_TAB],
		"joy_buttons": [JOY_BUTTON_LEFT_SHOULDER], "joy_axes": []},
	"open_journal": {"label": "Open journal", "keys": [KEY_J],
		"joy_buttons": [JOY_BUTTON_RIGHT_SHOULDER], "joy_axes": []},
	"photo_mode": {"label": "Photo mode", "keys": [KEY_F2],
		"joy_buttons": [], "joy_axes": []},
}


static func apply_defaults() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var spec: Dictionary = ACTIONS[action]
		for keycode in spec["keys"]:
			var ev := InputEventKey.new()
			ev.physical_keycode = keycode
			InputMap.action_add_event(action, ev)
		for button in spec["joy_buttons"]:
			var ev := InputEventJoypadButton.new()
			ev.button_index = button
			InputMap.action_add_event(action, ev)
		for axis_pair in spec["joy_axes"]:
			var ev := InputEventJoypadMotion.new()
			ev.axis = axis_pair[0]
			ev.axis_value = axis_pair[1]
			InputMap.action_add_event(action, ev)


static func serialize() -> Dictionary:
	# JSON-friendly snapshot of the current bindings.
	var out: Dictionary = {}
	for action in ACTIONS:
		var keys: Array = []
		var buttons: Array = []
		var axes: Array = []
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				keys.append(int((ev as InputEventKey).physical_keycode))
			elif ev is InputEventJoypadButton:
				buttons.append(int((ev as InputEventJoypadButton).button_index))
			elif ev is InputEventJoypadMotion:
				var motion := ev as InputEventJoypadMotion
				axes.append([int(motion.axis), signf(motion.axis_value)])
		out[action] = {"keys": keys, "joy_buttons": buttons, "joy_axes": axes}
	return out


static func apply_saved(saved: Dictionary) -> void:
	# Start from defaults, then replace each action the save mentions, so a
	# partial or old save can never leave an action with no binding at all
	# unless the player deliberately cleared it.
	apply_defaults()
	for action in saved:
		if not ACTIONS.has(action) or typeof(saved[action]) != TYPE_DICTIONARY:
			continue
		var spec: Dictionary = saved[action]
		InputMap.action_erase_events(action)
		for keycode in spec.get("keys", []):
			var ev := InputEventKey.new()
			ev.physical_keycode = int(keycode)
			InputMap.action_add_event(action, ev)
		for button in spec.get("joy_buttons", []):
			var ev := InputEventJoypadButton.new()
			ev.button_index = int(button)
			InputMap.action_add_event(action, ev)
		for axis_pair in spec.get("joy_axes", []):
			if typeof(axis_pair) == TYPE_ARRAY and axis_pair.size() == 2:
				var ev := InputEventJoypadMotion.new()
				ev.axis = int(axis_pair[0])
				ev.axis_value = float(axis_pair[1])
				InputMap.action_add_event(action, ev)


static func conflict_for(action: String, event: InputEvent) -> String:
	# Name of another action already using this exact key/button, or "".
	for other in ACTIONS:
		if other == action:
			continue
		for ev in InputMap.action_get_events(other):
			if event is InputEventKey and ev is InputEventKey \
					and (ev as InputEventKey).physical_keycode \
					== (event as InputEventKey).physical_keycode:
				return other
			if event is InputEventJoypadButton and ev is InputEventJoypadButton \
					and (ev as InputEventJoypadButton).button_index \
					== (event as InputEventJoypadButton).button_index:
				return other
	return ""


static func rebind(action: String, event: InputEvent) -> String:
	# Replace bindings of the same kind (key replaces keys, pad button
	# replaces pad buttons) so the other device keeps working. Returns the
	# conflicting action name if the input was stolen from it, else "".
	var conflict := conflict_for(action, event)
	if conflict != "":
		# Steal it: remove that one event from the other action.
		for ev in InputMap.action_get_events(conflict):
			if (event is InputEventKey and ev is InputEventKey \
					and (ev as InputEventKey).physical_keycode \
					== (event as InputEventKey).physical_keycode) \
					or (event is InputEventJoypadButton \
					and ev is InputEventJoypadButton \
					and (ev as InputEventJoypadButton).button_index \
					== (event as InputEventJoypadButton).button_index):
				InputMap.action_erase_event(conflict, ev)
	for ev in InputMap.action_get_events(action):
		if (event is InputEventKey and ev is InputEventKey) \
				or (event is InputEventJoypadButton and ev is InputEventJoypadButton):
			InputMap.action_erase_event(action, ev)
	InputMap.action_add_event(action, event)
	return conflict


static func binding_label(action: String) -> String:
	var parts: Array[String] = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			parts.append(OS.get_keycode_string((ev as InputEventKey).physical_keycode))
		elif ev is InputEventJoypadButton:
			parts.append("Pad " + _joy_button_name((ev as InputEventJoypadButton).button_index))
		elif ev is InputEventJoypadMotion:
			var motion := ev as InputEventJoypadMotion
			parts.append("Pad " + _joy_axis_name(motion.axis, motion.axis_value))
	return " / ".join(parts) if not parts.is_empty() else "(unbound)"


static func _joy_button_name(button: int) -> String:
	var names := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X",
		JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
		JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right"}
	return names.get(button, "button %d" % button)


static func _joy_axis_name(axis: int, value: float) -> String:
	if axis == JOY_AXIS_TRIGGER_LEFT:
		return "LT"
	if axis == JOY_AXIS_TRIGGER_RIGHT:
		return "RT"
	if axis == JOY_AXIS_LEFT_X:
		return "stick left" if value < 0.0 else "stick right"
	return "axis %d" % axis


static func self_test() -> Array[String]:
	var failures: Array[String] = []
	apply_defaults()
	if not InputMap.action_has_event("bell", _key_event(KEY_B)):
		failures.append("default bell key missing")
	var ev := _key_event(KEY_G)
	rebind("bell", ev)
	if not InputMap.action_has_event("bell", ev):
		failures.append("rebind did not apply")
	var snapshot := serialize()
	apply_defaults()
	apply_saved(snapshot)
	if not InputMap.action_has_event("bell", _key_event(KEY_G)):
		failures.append("saved binding did not restore")
	if binding_label("bell").contains("Pad"):
		pass  # pad binding survived the keyboard rebind, as designed
	else:
		failures.append("keyboard rebind wiped the pad binding")
	apply_defaults()  # leave the game exactly as found
	return failures


static func _key_event(keycode: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	return ev
