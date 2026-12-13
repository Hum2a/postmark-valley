# MenuFocus — controller/keyboard navigation for every menu (#63).
# Godot moves a "focus" highlight between controls with the ui_up/down/
# left/right/accept/cancel actions; this makes sure those actions exist
# (D-pad + left stick + A/B included), wires each panel's controls into a
# wrap-around chain, and focuses the first control when a panel opens.
# The visible highlight itself is the Button focus style in the UI theme.
extends RefCounted


static func ensure_ui_actions() -> void:
	_add("ui_accept", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE], [JOY_BUTTON_A], [])
	_add("ui_cancel", [KEY_ESCAPE], [JOY_BUTTON_B], [])
	_add("ui_up", [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add("ui_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add("ui_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add("ui_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_add("ui_focus_next", [KEY_TAB], [JOY_BUTTON_RIGHT_SHOULDER], [])
	_add("ui_focus_prev", [], [JOY_BUTTON_LEFT_SHOULDER], [])


static func _add(action: String, keys: Array, buttons: Array, axes: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for keycode in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)
	for button in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)
	for pair in axes:
		var ev := InputEventJoypadMotion.new()
		ev.axis = pair[0]
		ev.axis_value = pair[1]
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)


static func focusable_controls(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	_collect(root, out)
	return out


static func _collect(node: Node, out: Array[Control]) -> void:
	for child in node.get_children():
		if child is Control:
			var control := child as Control
			if not control.visible:
				continue
			if (control is Button or control is OptionButton \
					or control is CheckBox or control is HSlider) \
					and control.focus_mode != Control.FOCUS_NONE \
					and not (control is BaseButton and (control as BaseButton).disabled):
				out.append(control)
		_collect(child, out)


static func wire_and_focus(root: Node) -> Control:
	# Chain controls top-to-bottom with wrap-around, then focus the first.
	var controls := focusable_controls(root)
	for i in controls.size():
		var control := controls[i]
		var prev := controls[(i - 1 + controls.size()) % controls.size()]
		var next := controls[(i + 1) % controls.size()]
		control.focus_neighbor_top = control.get_path_to(prev)
		control.focus_neighbor_bottom = control.get_path_to(next)
		control.focus_previous = control.get_path_to(prev)
		control.focus_next = control.get_path_to(next)
	if controls.is_empty():
		return null
	controls[0].grab_focus()
	return controls[0]


static func self_test(panel: Node) -> Array[String]:
	var failures: Array[String] = []
	ensure_ui_actions()
	for action in ["ui_accept", "ui_cancel", "ui_up", "ui_down"]:
		var has_pad := false
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				has_pad = true
		if not has_pad:
			failures.append(action + " has no controller binding")
	var controls := focusable_controls(panel)
	if controls.size() < 2:
		failures.append("title panel has fewer than 2 focusable controls")
	else:
		wire_and_focus(panel)
		if controls[0].focus_neighbor_bottom == NodePath(""):
			failures.append("focus neighbours not wired")
		if panel.get_viewport().gui_get_focus_owner() != controls[0]:
			failures.append("first menu control did not take focus")
	return failures
