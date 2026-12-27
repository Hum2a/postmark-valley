# HUD, menus, panels, sorting UI and toasts (MUD-178 split from main.gd).
# Holds a weak reference to the Main node (`g`) and drives its UI state;
# behaviour is unchanged from when this code lived in main.gd.
extends RefCounted

const SaveSystemScript = preload("res://scripts/save_system.gd")

# Mirrors Main.GameState (kept in sync; MUD-197 owns the real enum).
const GameState = {"TITLE": 0, "PLAYING": 1, "PAUSED": 2, "SUMMARY": 3, "CUTSCENE": 4, "ENDING": 5, "FREE_ROAM": 6}

var _g_ref: WeakRef
var g:
	get:
		return _g_ref.get_ref()


func _init(game: Node) -> void:
	_g_ref = weakref(game)


func _show_panel(panel: Control, show: bool, animate: bool = true) -> void:
	if panel == null:
		return
	if g._panel_tweens.has(panel):
		var old = g._panel_tweens[panel] as Tween
		if old and old.is_valid():
			old.kill()
	if show:
		panel.visible = true
		if animate and not g._autotest:
			panel.modulate = Color(1, 1, 1, 0)
			panel.scale = Vector2(0.985, 0.985)
			panel.pivot_offset = panel.size * 0.5
			var tween = g.create_tween().set_parallel(true)
			tween.tween_property(panel, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(panel, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			g._panel_tweens[panel] = tween
		else:
			panel.modulate = Color.WHITE
			panel.scale = Vector2.ONE
	else:
		if animate and panel.visible and not g._autotest:
			var tween = g.create_tween().set_parallel(true)
			tween.tween_property(panel, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tween.tween_property(panel, "scale", Vector2(0.99, 0.99), 0.18)
			tween.chain().tween_callback(func() -> void:
				panel.visible = false
				panel.modulate = Color.WHITE
				panel.scale = Vector2.ONE)
			g._panel_tweens[panel] = tween
		else:
			panel.visible = false
			panel.modulate = Color.WHITE
			panel.scale = Vector2.ONE


func _style(bg: Color, radius: int = 12) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


func _make_label(parent: Node, text: String, size: int,
		colour: Color = Color(1, 0.98, 0.94)) -> Label:
	var label = Label.new()
	label.text = text
	# Text size setting (#263): remember the unscaled size so
	# apply_text_scale() can re-derive it at 100/125/150%.
	label.set_meta("base_font_size", size)
	label.add_theme_font_size_override("font_size", int(round(size * g.text_scale)))
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _make_button(parent: Control, text: String, callable: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 48)
	button.set_meta("base_font_size", 21)
	button.add_theme_font_size_override("font_size", int(round(21 * g.text_scale)))
	button.add_theme_stylebox_override("normal", _style(Color(0.72, 0.22, 0.2, 0.95)))
	button.add_theme_stylebox_override("hover", _style(Color(0.85, 0.3, 0.26, 0.98)))
	button.add_theme_stylebox_override("pressed", _style(Color(0.55, 0.16, 0.15, 0.98)))
	button.add_theme_color_override("font_color", Color(1, 0.98, 0.94))
	button.pressed.connect(func() -> void:
		g.audio.play("click")
		callable.call())
	parent.add_child(button)
	return button


func _make_check(parent: Control, text: String, on: bool, callable: Callable) -> CheckBox:
	var check = CheckBox.new()
	check.text = text
	check.button_pressed = on
	check.set_meta("base_font_size", 18)
	check.add_theme_font_size_override("font_size", int(round(18 * g.text_scale)))
	check.add_theme_color_override("font_color", Color(0.32, 0.27, 0.22))
	check.toggled.connect(callable)
	parent.add_child(check)
	return check


func apply_text_scale() -> void:
	# #263: rescale every HUD/dialogue control that recorded its base size.
	if g._hud:
		_apply_text_scale_to(g._hud)


func _apply_text_scale_to(node: Node) -> void:
	if node is Control and node.has_meta("base_font_size"):
		(node as Control).add_theme_font_size_override("font_size",
			int(round(float(node.get_meta("base_font_size")) * g.text_scale)))
	for child in node.get_children():
		_apply_text_scale_to(child)


func _centre_card(title: String) -> VBoxContainer:
	var dim = ColorRect.new()
	dim.color = Color(0.08, 0.1, 0.16, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	g._hud.add_child(dim)
	var centre = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(centre)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.98, 0.95, 0.88, 0.97), 18))
	centre.add_child(panel)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var heading = _make_label(box, title, 40, Color(0.45, 0.16, 0.14))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dim.visible = false
	dim.set_meta("box", box)
	return box


func _setup_ui() -> void:
	g._hud = CanvasLayer.new()
	g.add_child(g._hud)
	# Status (top-left).
	var status_panel = PanelContainer.new()
	g._status_panel = status_panel
	status_panel.position = Vector2(14, 12)
	status_panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.16, 0.24, 0.72)))
	g._hud.add_child(status_panel)
	g._status_label = _make_label(status_panel, "", 17)
	# Objective + compass (top-centre).
	var objective_panel = PanelContainer.new()
	g._objective_panel = objective_panel
	objective_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	objective_panel.offset_left = -225
	objective_panel.offset_right = 225
	objective_panel.offset_top = 12
	objective_panel.custom_minimum_size = Vector2(450, 0)
	objective_panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.16, 0.24, 0.72)))
	g._hud.add_child(objective_panel)
	var objective_row = HBoxContainer.new()
	objective_row.alignment = BoxContainer.ALIGNMENT_CENTER
	objective_panel.add_child(objective_row)
	g._compass_label = _make_label(objective_row, "▲", 24, Color(1.0, 0.82, 0.35))
	g._compass_label.pivot_offset = Vector2(12, 16)
	g._objective_label = _make_label(objective_row, "", 18)
	# Toast + prompt + controls hint.
	g._toast_label = _make_label(g._hud, "", 23, Color(1.0, 0.95, 0.8))
	g._toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	g._toast_label.offset_left = -420
	g._toast_label.offset_right = 420
	g._toast_label.offset_top = 72
	g._toast_label.custom_minimum_size = Vector2(840, 0)
	g._toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g._autosave_icon = _make_label(g._hud, "↻", 22, Color(1.0, 0.95, 0.8))
	g._autosave_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	g._autosave_icon.offset_left = -190
	g._autosave_icon.offset_right = -162
	g._autosave_icon.offset_top = 10
	g._autosave_icon.pivot_offset = Vector2(14, 14)
	g._autosave_icon.visible = false
	g._autosave_label = _make_label(g._hud, tr("Autosaving…"), 18, Color(1.0, 0.95, 0.8))
	g._autosave_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	g._autosave_label.offset_left = -190
	g._autosave_label.offset_right = -14
	g._autosave_label.offset_top = 12
	g._autosave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	g._autosave_label.pivot_offset = Vector2(12, 12)
	g._autosave_label.visible = false
	g._prompt_label = _make_label(g._hud, "", 24, Color(1.0, 0.9, 0.55))
	g._prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	g._prompt_label.offset_left = -300
	g._prompt_label.offset_right = 300
	g._prompt_label.offset_top = -118
	g._prompt_label.custom_minimum_size = Vector2(600, 0)
	g._prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Caption line (#265): small text for audio cues, off by default.
	g._caption_label = _make_label(g._hud, "", 20, Color(1, 1, 1))
	g._caption_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	g._caption_label.offset_left = -300
	g._caption_label.offset_right = 300
	g._caption_label.offset_top = -84
	g._caption_label.custom_minimum_size = Vector2(600, 0)
	g._caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g._caption_label.visible = false
	var hint = _make_label(g._hud, _base_controls_hint(),
		16, Color(1, 1, 1, 0.85))
	g._hint_label = hint
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 14
	hint.offset_top = -34
	# Dialogue box.
	var dialogue_dim = PanelContainer.new()
	dialogue_dim.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue_dim.offset_left = -380
	dialogue_dim.offset_right = 380
	dialogue_dim.offset_top = -215
	dialogue_dim.offset_bottom = -55
	dialogue_dim.custom_minimum_size = Vector2(760, 0)
	dialogue_dim.add_theme_stylebox_override("panel", _style(Color(0.98, 0.95, 0.88, 0.97), 16))
	g._hud.add_child(dialogue_dim)
	var dialogue_box = VBoxContainer.new()
	dialogue_dim.add_child(dialogue_box)
	g._dialogue_name = _make_label(dialogue_box, "", 22, Color(0.45, 0.16, 0.14))
	g._dialogue_text = _make_label(dialogue_box, "", 24, Color(0.2, 0.17, 0.14))
	g._dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var dialogue_hint = _make_label(dialogue_box, tr("E — close"), 15, Color(0.45, 0.4, 0.35))
	dialogue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	g._dialogue_panel = dialogue_dim
	g._dialogue_panel.visible = false
	_build_title()
	_build_pause()
	_build_controls()
	_build_summary()
	_build_sorting()


func _build_sorting() -> void:
	var box = _centre_card(tr("Sort Today's Mail"))
	g._sorting_panel = box.get_parent().get_parent().get_parent()
	g._sorting_box = VBoxContainer.new()
	g._sorting_box.add_theme_constant_override("separation", 10)
	box.add_child(g._sorting_box)


func _maybe_open_sorting() -> void:
	# Day 1-2 are for learning to ride and deliver; the sorting mini-game is
	# introduced on Day 3 (docs/story-script.md) so it never blocks first launch.
	if g.day_cycle.day < 3:
		return
	if g.sorting_enabled and not g.sorting_done_today and not g._autotest \
			and not g.delivery_manager.picked_up_today and g.state == GameState.PLAYING:
		_open_sorting()


func _open_sorting() -> void:
	g._sorting.setup(g.delivery_manager.todays_targets, g.delivery_manager.todays_mail)
	g._sorting_selected = ""
	g.bike.set("controls_enabled", false)
	g.day_cycle.set("paused", true)
	_refresh_sorting_ui()
	_show_panel(g._sorting_panel, true)


func _close_sorting() -> void:
	g.sorting_done_today = true
	_show_panel(g._sorting_panel, false)
	if g.is_riding():
		g.bike.set("controls_enabled", true)
		g.day_cycle.set("paused", false)
	_toast(tr("Mail sorted! Pick up the satchel when you're ready."))
	g._refresh_markers()


func _try_sort(home_id: String, hole: String) -> void:
	if g._sorting.sort_item(home_id, hole):
		g.audio.play("pickup")
		g._sorting_selected = ""
		if g._sorting.is_complete():
			_close_sorting()
			return
	else:
		_toast(tr("Not that pigeonhole — no rush, try another."))
	_refresh_sorting_ui()


func _refresh_sorting_ui() -> void:
	for child in g._sorting_box.get_children():
		child.queue_free()
	g._sorting_hole_buttons.clear()
	var hint = _make_label(g._sorting_box,
		tr("Drag (or tap) each letter to its pigeonhole. %s. Never timed.") % g._sorting.progress_text(),
		17, Color(0.32, 0.27, 0.22))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for item in g._sorting.items:
		if item["sorted"]:
			continue
		var home_id: String = item["home_id"]
		var letter = _make_button(g._sorting_box,
			tr("%s for %s") % [g.delivery_manager.mail_display(home_id),
				g.delivery_manager.home_name(home_id)],
			func() -> void: g._sorting_selected = home_id)
		# Drag support: press, drag over a pigeonhole, release to drop.
		letter.button_down.connect(func() -> void: g._sorting_selected = home_id)
		letter.button_up.connect(func() -> void:
			var mouse = g.get_viewport().get_mouse_position()
			for hole in g._sorting_hole_buttons.keys():
				if (g._sorting_hole_buttons[hole] as Button).get_global_rect().has_point(mouse):
					_try_sort(home_id, hole)
					return)
	for home_id in g.delivery_manager.todays_targets:
		var hole: String = home_id
		var hole_button = _make_button(g._sorting_box,
			tr("▤ %s pigeonhole") % g.delivery_manager.home_name(hole),
			func() -> void:
				if g._sorting_selected != "":
					_try_sort(g._sorting_selected, hole))
		g._sorting_hole_buttons[hole] = hole_button
	_make_button(g._sorting_box, tr("Auto-sort for me"), func() -> void:
		g._sorting.auto_sort()
		_close_sorting())
	_make_button(g._sorting_box, tr("Skip sorting today"), func() -> void:
		g._sorting.skip()
		_close_sorting())


func _build_title() -> void:
	var box = _centre_card(tr("Postmark Valley"))
	g._title_panel = box.get_parent().get_parent().get_parent()
	# Large text plus all three saved slots can also make the card too tall.
	var centre := box.get_parent().get_parent() as CenterContainer
	var title_scroll := ScrollContainer.new()
	title_scroll.name = "TitleScroll"
	title_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	title_scroll.follow_focus = true
	g._title_panel.add_child(title_scroll)
	title_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.reparent(title_scroll, false)
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sub = _make_label(box, tr("A cosy village postman game.\nRide the round, deliver the parcels,\nwatch the seasons change the routes."),
		20, Color(0.32, 0.27, 0.22))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_button(box, tr("Start new game"), func() -> void: g.new_game())
	g._continue_button = _make_button(box, tr("Continue"), func() -> void: g.continue_game())
	g._continue_button.visible = g.SaveSystemScript.any_save_exists()
	for slot in range(1, g.SaveSystemScript.SLOT_COUNT + 1):
		var meta: Dictionary = g.SaveSystemScript.slot_metadata(slot)
		if not meta.is_empty():
			var captured = slot
			_make_button(box, tr("Continue slot %d — Day %d") % [slot, int(meta.get("day", 1))],
				func() -> void:
					g.current_slot = captured
					g.continue_game())
	var controls = _make_label(box,
		tr("W/S or arrow keys ride  •  A/D steer  •  Space brake\nE interact  •  B bell  •  R back on the road  •  Esc pause  •  M mute\nController: stick steer  •  RT pedal  •  LT brake  •  A interact  •  X bell"),
		16, Color(0.45, 0.4, 0.35))
	# Keep the longest translated line from sizing the whole title card.
	controls.name = "TitleControlsHint"
	controls.custom_minimum_size.x = 760
	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g._title_panel.visible = true


func _build_pause() -> void:
	var box = _centre_card(tr("Paused"))
	g._pause_panel = box.get_parent().get_parent().get_parent()
	# The pause list is longer than the screen now, so it scrolls.
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 540)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var inner = VBoxContainer.new()
	inner.add_theme_constant_override("separation", 12)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	box = inner
	_make_button(box, tr("Resume"), func() -> void: g._set_paused(false))
	_make_button(box, tr("Save game"), func() -> void:
		if g.save_game():
			_toast(tr("Game saved.")))
	_make_button(box, tr("Load game"), func() -> void:
		if g.load_game():
			g._set_paused(false)
			_toast(tr("Game loaded.")))
	for slot in range(1, g.SaveSystemScript.SLOT_COUNT + 1):
		var captured = slot
		_make_button(box, tr("Save to slot %d") % slot, func() -> void:
			if g.save_game(captured):
				_toast(tr("Saved to slot %d.") % captured))
	_make_button(box, tr("Restart today"), func() -> void: g.restart_day())
	var season_button = _make_button(box, tr("Change season (test)"), func() -> void:
		g.season_manager.cycle_season()
		_toast(tr("Season: %s") % g.season_manager.season_name()))
	# Season cycling is a debug tool only; players get the story schedule.
	season_button.visible = OS.is_debug_build()
	_make_button(box, tr("Advance time 2 hours"), func() -> void:
		g.day_cycle.advance_hours(2.0)
		_toast(tr("Time: %s") % g.day_cycle.time_string()))
	var volume_row = HBoxContainer.new()
	box.add_child(volume_row)
	_make_label(volume_row, tr("Volume"), 18, Color(0.32, 0.27, 0.22))
	g._volume_slider = HSlider.new()
	g._volume_slider.min_value = 0.0
	g._volume_slider.max_value = 1.0
	g._volume_slider.step = 0.05
	g._volume_slider.custom_minimum_size = Vector2(210, 36)
	g._volume_slider.value_changed.connect(func(value: float) -> void: g.audio.set_volume(value))
	volume_row.add_child(g._volume_slider)
	g._mute_check = _make_check(volume_row, tr("Mute"), g.audio.muted,
		func(on: bool) -> void: g.audio.set_muted(on))
	g._journal_label = _make_label(box, "", 16, Color(0.32, 0.27, 0.22))
	for kind in ["paint", "bell", "basket"]:
		var captured_kind: String = kind
		_make_button(box, tr("Bike %s: change") % kind, func() -> void:
			var entry: Dictionary = g.cosmetics.cycle(captured_kind,
				g.delivery_manager.trust_by_home)
			if not entry.is_empty():
				g._apply_cosmetics()
				_toast(tr("Bike %s: %s") % [captured_kind, str(entry.get("name", ""))]))
	_make_check(box, tr("Sorting mini-game each morning"), g.sorting_enabled,
		func(on: bool) -> void:
			g.sorting_enabled = on
			if not on:
				g.sorting_done_today = true)
	# Graphics quality preset (#330), applied and saved straight away.
	_make_label(box, tr("Graphics"), 20, Color(0.45, 0.16, 0.14))
	g._quality_button = _make_button(box, "", func() -> void: g.cycle_quality())
	# Accessibility settings (#263/#265), saved straight away.
	_make_label(box, tr("Accessibility"), 20, Color(0.45, 0.16, 0.14))
	g._reduce_motion_check = _make_check(box, tr("Reduce motion"),
		g.reduce_motion_enabled, func(on: bool) -> void: g.set_reduce_motion(on))
	g._captions_check = _make_check(box, tr("Captions for sounds"),
		g.captions_enabled, func(on: bool) -> void: g.set_captions(on))
	g._text_size_button = _make_button(box, "", func() -> void: g.cycle_text_scale())
	_make_button(box, tr("Controls…"), func() -> void:
		_refresh_controls_ui()
		_show_panel(g._controls_panel, true))
	_make_button(box, tr("Quit to title"), func() -> void:
		_show_panel(g._pause_panel, false, false)
		g.set_state(GameState.TITLE)
		g.bike.set("controls_enabled", false)
		g.day_cycle.set("paused", true)
		g._continue_button.visible = g.SaveSystemScript.any_save_exists()
		_show_panel(g._title_panel, true))
	_sync_audio_controls()


func _build_controls() -> void:
	# Controls screen (#266): click an action, press a key. Controller
	# bindings are untouched and keep working alongside.
	var box = _centre_card(tr("Controls"))
	g._controls_panel = box.get_parent().get_parent().get_parent()
	var hint = _make_label(box,
		tr("Click an action, then press the key you want. Esc cancels.\nController controls stay as they are."),
		16, Color(0.45, 0.4, 0.35))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var inner = VBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	for entry in g.REMAPPABLE_ACTIONS:
		var action_name: String = entry[0]
		var row = HBoxContainer.new()
		inner.add_child(row)
		var name_label = _make_label(row, tr(entry[1]), 18, Color(0.32, 0.27, 0.22))
		name_label.custom_minimum_size = Vector2(240, 0)
		var captured := action_name
		var key_button = _make_button(row, "", func() -> void:
			g._rebinding_action = captured
			_refresh_controls_ui())
		key_button.custom_minimum_size = Vector2(220, 44)
		g._control_buttons[action_name] = key_button
	_make_button(box, tr("Reset controls to defaults"), func() -> void:
		g._rebinding_action = ""
		g.reset_key_bindings())
	_make_button(box, tr("Back"), func() -> void:
		g._rebinding_action = ""
		_show_panel(g._controls_panel, false))
	_refresh_controls_ui()


func _refresh_controls_ui() -> void:
	for action_name in g._control_buttons:
		var button: Button = g._control_buttons[action_name]
		if g._rebinding_action == action_name:
			button.text = tr("Press a key… (Esc cancels)")
		else:
			button.text = g.binding_text(action_name)


func _sync_accessibility_controls() -> void:
	if g._reduce_motion_check:
		g._reduce_motion_check.set_pressed_no_signal(g.reduce_motion_enabled)
	if g._captions_check:
		g._captions_check.set_pressed_no_signal(g.captions_enabled)
	if g._quality_button:
		g._quality_button.text = tr("Graphics quality: %s") % tr(g.current_quality)
	if g._text_size_button:
		g._text_size_button.text = tr("Text size: %d%%") % int(round(g.text_scale * 100.0))


func _build_summary() -> void:
	var box = _centre_card(tr("Round Complete"))
	g._summary_panel = box.get_parent().get_parent().get_parent()
	g._summary_label = _make_label(box, "", 21, Color(0.32, 0.27, 0.22))
	g._summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_button(box, tr("Start next day"), func() -> void: g.start_next_day())


func _sync_audio_controls() -> void:
	if g._volume_slider:
		g._volume_slider.set_value_no_signal(g.audio.volume)
	if g._mute_check:
		g._mute_check.set_pressed_no_signal(g.audio.muted)
	_sync_accessibility_controls()


func _toast(text: String) -> void:
	g._toast_label.text = text
	g._toast_label.modulate.a = 0.0
	g._toast_timer = 4.5


func _base_controls_hint() -> String:
	return tr("W/S ride  •  A/D steer  •  Space brake  •  E interact  •  B bell  •  R post office  •  Esc pause")


# Text relayout (font shaping) is the expensive part of a HUD refresh, and in the
# single-threaded web build it runs on the main thread. Refresh the text a few
# times a second instead of every frame (#286); only the cheap prompt pulse
# stays per-frame.
const HUD_REFRESH_SECONDS: float = 0.1
var _hud_timer: float = 0.0
var hud_refresh_count: int = 0


func _update_hud_throttled(delta: float) -> void:
	_hud_timer -= delta
	if _hud_timer <= 0.0:
		_hud_timer = HUD_REFRESH_SECONDS
		_update_hud()
	elif g._prompt_label.text != "":
		g._prompt_label.modulate.a = 0.82 + sin(g._elapsed * 4.0) * 0.18


func _update_hud() -> void:
	hud_refresh_count += 1
	var hud_visible = g.is_riding() or g.state == GameState.CUTSCENE
	g._status_panel.visible = hud_visible
	g._objective_panel.visible = hud_visible
	g._hint_label.visible = hud_visible
	var hint_text: String = g.tutorial_hint()
	if hint_text == "":
		hint_text = _base_controls_hint()
	if g._hint_label.text != hint_text:
		g._hint_label.text = hint_text
	var status_text: String = tr("%s  •  %s  •  %s\n%s  •  Delivered: %d/%d\nTrust: %d  •  %s km/h") % [
		g.day_cycle.calendar_text(), g.day_cycle.time_string(), g.season_manager.season_name(),
		g.delivery_manager.satchel_summary(), g.delivery_manager.delivered_count(),
		g.delivery_manager.parcels_total(), g.delivery_manager.trust,
		str(int(round(g.bike.call("speed_kmh"))))]
	var request_line: String = g.requests.hud_text()
	if request_line != "":
		status_text += "\n" + request_line
	g._status_label.text = status_text
	var obj = g.objective()
	var target_pos: Vector3 = obj["position"]
	var dist = g.bike.global_position.distance_to(target_pos)
	g._objective_label.text = tr("  %s  (%dm)") % [obj["text"], int(round(dist))]
	var to_target = target_pos - g.bike.global_position
	to_target.y = 0.0
	if to_target.length() > 0.5:
		var local: Vector3 = g.bike.global_transform.basis.inverse() * to_target.normalized()
		g._compass_label.rotation = atan2(local.x, -local.z)
	if g.is_riding() and not g._dialogue_open:
		var target = g._nearest_interactable()
		g._prompt_label.text = target.get("prompt", "")
		g._prompt_label.modulate.a = 0.82 + sin(g._elapsed * 4.0) * 0.18
	else:
		g._prompt_label.text = ""
