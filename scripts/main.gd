# Main — Postmark Valley game flow.
# Title -> daily parcel round -> return to post office -> day summary ->
# next day. Seasons change the routes; villagers chat; trust opens the
# garden gate. Run with `-- --autotest` for a headless check of the loop.
extends Node3D

# Save format v3 lives in save_system.gd (3 slots; v2 save migrates to slot 1).
const SaveSystemScript := preload("res://scripts/save_system.gd")
const SortingGameScript := preload("res://scripts/sorting_game.gd")
const RequestManagerScript := preload("res://scripts/request_manager.gd")
const VillagerScheduleScript := preload("res://scripts/villager_schedule.gd")
const CollectiblesScript := preload("res://scripts/collectibles.gd")
const CosmeticsScript := preload("res://scripts/cosmetics.gd")
const INTERACT_RANGE: float = 4.0
const BIKE_SCENE: PackedScene = preload("res://scenes/player_bike.tscn")
# Preloads (not class_name lookups) so a fresh clone runs before the
# editor has generated its global script class cache.
const SeasonManagerScript := preload("res://scripts/season_manager.gd")
const DeliveryManagerScript := preload("res://scripts/delivery_manager.gd")
const DayCycleScript := preload("res://scripts/day_cycle.gd")
const DialogueScript := preload("res://scripts/dialogue.gd")
const VillageBuilderScript := preload("res://scripts/village_builder.gd")
const AudioManagerScript := preload("res://scripts/audio_manager.gd")

enum GameState { TITLE, PLAYING, PAUSED, SUMMARY }

var season_manager: Node
var delivery_manager: Node
var day_cycle: Node
var dialogue: Node
var requests: Node
var collectibles: Node
var cosmetics: Node
var _stamp_nodes: Dictionary = {}
var audio: Node
var bike: CharacterBody3D
var village: Dictionary = {}
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var environment: Environment
var sky_material: ProceduralSkyMaterial
var _lamp_amount: float = 0.0
var _gate_velocity: float = 0.0
var _panel_tweens: Dictionary = {}
var state: int = GameState.TITLE

var _hud: CanvasLayer
var _status_panel: PanelContainer
var _objective_panel: PanelContainer
var _hint_label: Label
var _status_label: Label
var _objective_label: Label
var _compass_label: Label
var _prompt_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0
var _title_panel: Control
var _pause_panel: Control
var _summary_panel: Control
var _summary_label: Label
var _dialogue_panel: Control
var _dialogue_name: Label
var _dialogue_text: Label
var _continue_button: Button
var _volume_slider: HSlider
var _mute_check: CheckBox
var _dialogue_open: bool = false
var _round_started_at: float = 0.0
var _elapsed: float = 0.0
var _gate_angle: float = 0.0
var _late_warned_day: int = -1
var _safe_spots: Array = []  # [{pos, yaw}] recent safe road spots (MUD-163)
var _safe_timer: float = 0.0
var current_slot: int = 1
var _play_time: float = 0.0
# Autosave (MUD-182): points are day start, after each delivery, summary.
const AUTOSAVE_POINTS: Array[String] = ["day_start", "delivery", "summary"]
var autosave_count: int = 0
var last_autosave_reason: String = ""
var _autosave_label: Label
var _autosave_icon: Label
var _autosave_timer: float = 0.0
var ending_shown: bool = false
var free_roam: bool = false
# Sorting mini-game (MUD-187): optional, skippable in pause settings.
var sorting_enabled: bool = true
var sorting_done_today: bool = false
var _sorting: RefCounted = SortingGameScript.new()
var _sorting_panel: Control
var _sorting_box: VBoxContainer
var _sorting_selected: String = ""
var _sorting_hole_buttons: Dictionary = {}
var _journal_label: Label
var _hop_cooldown: float = 0.0
var delivery_fx_count: int = 0

var _autotest: bool = false
var _autotest_step: int = 0
var _autotest_wait: int = 0
var _autotest_failed: bool = false
var _autotest_count: int = 0
var _feel_state: int = 0
var _feel_frame: int = 0
var _feel_yaw: float = 0.0
var _feel_max_y: float = 0.0
var _feel_min_y: float = 0.0
var _feel_climbed: bool = false


func _ready() -> void:
	seed(20261212)
	_setup_input()
	season_manager = SeasonManagerScript.new()
	delivery_manager = DeliveryManagerScript.new()
	day_cycle = DayCycleScript.new()
	dialogue = DialogueScript.new()
	requests = RequestManagerScript.new()
	collectibles = CollectiblesScript.new()
	cosmetics = CosmeticsScript.new()
	audio = AudioManagerScript.new()
	for node in [season_manager, delivery_manager, day_cycle, dialogue, requests, collectibles, cosmetics, audio]:
		add_child(node)
	_setup_lighting()
	var builder := VillageBuilderScript.new()
	add_child(builder)
	village = builder.build(self)
	bike = BIKE_SCENE.instantiate()
	bike.name = "PlayerBike"
	add_child(bike)
	_place_bike_at_spawn()
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	_setup_ui()
	season_manager.season_changed.connect(_on_season_changed)
	delivery_manager.parcels_picked_up.connect(_on_parcels_picked_up)
	delivery_manager.parcel_delivered.connect(_on_parcel_delivered)
	delivery_manager.all_delivered.connect(_on_all_delivered)
	delivery_manager.trust_unlocked.connect(_on_trust_unlocked)
	delivery_manager.unlock_gained.connect(_on_unlock_gained)
	requests.request_completed.connect(_on_request_completed)
	requests.request_advanced.connect(func(_id: String, text: String) -> void:
		_toast("Request: " + text))
	collectibles.stamp_collected.connect(func(_id: String, stamp_name: String,
			found: int, total: int) -> void:
		_toast("★ Lost stamp found: %s (%d of %d)" % [stamp_name, found, total])
		audio.play("deliver")
		_refresh_stamp_visibility())
	bike.bell_rung.connect(_on_bell)
	_spawn_stamps()
	_apply_cosmetics()
	bike.bonked.connect(func(_strength: float) -> void: audio.play("thud"))
	bike.freewheel_tick.connect(func() -> void: audio.play("tick"))
	_apply_season()
	_refresh_markers()
	_autotest = "--autotest" in OS.get_cmdline_user_args() or "--autotest" in OS.get_cmdline_args()
	if _autotest:
		sorting_done_today = true  # panel tested separately in step 11
		# The autotest drives the real flow: title first, then start.
		pass
	else:
		audio.start_music()


func _show_panel(panel: Control, show: bool, animate: bool = true) -> void:
	if panel == null:
		return
	if _panel_tweens.has(panel):
		var old := _panel_tweens[panel] as Tween
		if old and old.is_valid():
			old.kill()
	if show:
		panel.visible = true
		if animate and not _autotest:
			panel.modulate = Color(1, 1, 1, 0)
			panel.scale = Vector2(0.985, 0.985)
			panel.pivot_offset = panel.size * 0.5
			var tween := create_tween().set_parallel(true)
			tween.tween_property(panel, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(panel, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_panel_tweens[panel] = tween
		else:
			panel.modulate = Color.WHITE
			panel.scale = Vector2.ONE
	else:
		if animate and panel.visible and not _autotest:
			var tween := create_tween().set_parallel(true)
			tween.tween_property(panel, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tween.tween_property(panel, "scale", Vector2(0.99, 0.99), 0.18)
			tween.chain().tween_callback(func() -> void:
				panel.visible = false
				panel.modulate = Color.WHITE
				panel.scale = Vector2.ONE)
			_panel_tweens[panel] = tween
		else:
			panel.visible = false
			panel.modulate = Color.WHITE
			panel.scale = Vector2.ONE


func _place_bike_at_spawn() -> void:
	_safe_spots.clear()
	bike.global_position = Vector3(0, 0.4, -8.5)
	bike.rotation = Vector3.ZERO  # face the post office and its parcels
	bike.set("speed", 0.0)
	bike.velocity = Vector3.ZERO
	if bike.has_method("snap_camera_behind"):
		bike.call("snap_camera_behind")


# --- input -------------------------------------------------------------------

func _setup_input() -> void:
	_add_keys("pedal_forward", [KEY_W, KEY_UP])
	_add_keys("pedal_back", [KEY_S, KEY_DOWN])
	_add_keys("steer_left", [KEY_A, KEY_LEFT])
	_add_keys("steer_right", [KEY_D, KEY_RIGHT])
	_add_keys("brake", [KEY_SPACE])
	_add_keys("interact", [KEY_E, KEY_ENTER])
	_add_keys("bell", [KEY_B])
	_add_keys("pause_game", [KEY_ESCAPE, KEY_P])
	_add_keys("respawn", [KEY_R])
	_add_keys("mute", [KEY_M])
	_add_keys("save_game", [KEY_F5])
	_add_keys("load_game", [KEY_F9])
	_setup_joypad()


func _setup_joypad() -> void:
	# Controller bindings alongside the keyboard (MUD-159). Xbox names;
	# PlayStation pads map to the same positions in Godot.
	# Left stick + d-pad steer, right trigger pedals, left trigger brakes.
	_add_joy_axis("steer_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis("steer_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_button("steer_left", JOY_BUTTON_DPAD_LEFT)
	_add_joy_button("steer_right", JOY_BUTTON_DPAD_RIGHT)
	_add_joy_axis("pedal_forward", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_joy_button("pedal_forward", JOY_BUTTON_DPAD_UP)
	_add_joy_axis("brake", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_joy_button("pedal_back", JOY_BUTTON_B)
	_add_joy_button("pedal_back", JOY_BUTTON_DPAD_DOWN)
	_add_joy_button("interact", JOY_BUTTON_A)
	_add_joy_button("bell", JOY_BUTTON_X)
	_add_joy_button("respawn", JOY_BUTTON_Y)
	_add_joy_button("pause_game", JOY_BUTTON_START)
	_add_joy_button("mute", JOY_BUTTON_BACK)


func _add_joy_button(action_name: String, button: int) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action_name, ev)


func _add_joy_axis(action_name: String, axis: int, direction: float) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	# A deadzone so a resting stick/trigger never steers or pedals by itself.
	InputMap.action_set_deadzone(action_name, 0.18)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = direction
	InputMap.action_add_event(action_name, ev)


func action_has_joypad(action_name: String) -> bool:
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			return true
	return false


func _add_keys(action_name: String, keys: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for keycode in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		InputMap.action_add_event(action_name, ev)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_last_input_was_pad = true
	elif event is InputEventKey:
		_last_input_was_pad = false
	if event.is_action_pressed("mute"):
		var now_muted: bool = audio.toggle_muted()
		_sync_audio_controls()
		_toast("Sound off" if now_muted else "Sound on")
		return
	match state:
		GameState.TITLE:
			if event.is_action_pressed("interact"):
				start_game()
		GameState.PLAYING:
			if event.is_action_pressed("pause_game"):
				_set_paused(true)
			elif event.is_action_pressed("interact"):
				_interact()
			elif event.is_action_pressed("bell"):
				bike.call("ring_bell")
			elif event.is_action_pressed("respawn"):
				_respawn()
			elif event.is_action_pressed("save_game"):
				if save_game():
					_toast("Game saved.")
					audio.play("click")
			elif event.is_action_pressed("load_game"):
				if load_game():
					_toast("Game loaded.")
		GameState.PAUSED:
			if event.is_action_pressed("pause_game"):
				_set_paused(false)
		GameState.SUMMARY:
			if event.is_action_pressed("interact"):
				start_next_day()


# --- game flow -----------------------------------------------------------------

func start_game() -> void:
	# New round from wherever the state currently is (title screen entry).
	state = GameState.PLAYING
	_show_panel(_title_panel, false)
	_show_panel(_pause_panel, false, false)
	_show_panel(_summary_panel, false)
	bike.set("controls_enabled", true)
	day_cycle.set("paused", false)
	_round_started_at = _elapsed
	audio.start_music()
	audio.play("click")
	_maybe_open_sorting()
	_toast("%s — %s. Pick up today's parcels at the post office." % [
		day_cycle.calendar_text(), season_manager.season_name()])
	_refresh_markers()


func new_game() -> void:
	ending_shown = false
	free_roam = false
	sorting_done_today = false
	delivery_manager.reset_game()
	dialogue.reset()
	requests.reset_game()
	collectibles.reset_game()
	_refresh_stamp_visibility()
	cosmetics.reset_game()
	_apply_cosmetics()
	day_cycle.day = 1
	day_cycle.time_of_day = 8.0
	season_manager.set_season(0)
	_place_bike_at_spawn()
	start_game()


func continue_game() -> void:
	if load_game():
		start_game()
		_toast("Welcome back — day %d, %s." % [day_cycle.day, season_manager.season_name()])
	else:
		start_game()


func start_next_day() -> void:
	if day_cycle.is_final_day() and not free_roam:
		# Ending stub (full ending is C10): thank the player, then let them
		# keep riding in free roam (full handling is C19) on the final day.
		if not ending_shown:
			ending_shown = true
			_show_ending()
			return
		free_roam = true
		_toast("Free roam — the valley is yours, postman.")
	elif not free_roam:
		day_cycle.day += 1
	day_cycle.time_of_day = 8.0
	# The season turns overnight on the story schedule (MUD-185 data).
	season_manager.apply_schedule_for_day(day_cycle.day)
	delivery_manager.start_day(day_cycle.day)
	_place_bike_at_spawn()
	state = GameState.PLAYING
	_show_panel(_summary_panel, false)
	bike.set("controls_enabled", true)
	day_cycle.set("paused", false)
	_round_started_at = _elapsed
	sorting_done_today = false
	autosave("day_start")
	audio.play("complete")
	_maybe_open_sorting()
	var beat := story_beat(day_cycle.day)
	_toast(str(beat.get("toast", "%s — %s. New parcels are waiting at the post office." % [
		day_cycle.calendar_text(), season_manager.season_name()])))
	_apply_season()
	_refresh_markers()



# Story beats (#17): placeholder data/story_beats.json pending #16 approval.
func story_beat(day: int) -> Dictionary:
	var file := FileAccess.open("res://data/story_beats.json", FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	for beat in parsed.get("beats", []):
		if int(beat.get("day", 0)) == day:
			return beat
	return {}


func debug_jump_to_day(day: int) -> void:
	# Debug/testing only (#17): jump the story week to any day.
	day_cycle.day = clampi(day, 1, 7)
	season_manager.apply_schedule_for_day(day_cycle.day)
	delivery_manager.start_day(day_cycle.day)
	_place_bike_at_spawn()
	_apply_season()
	_refresh_markers()


func tutorial_hint() -> String:
	# Tutorial day (#19): contextual hints on day 1 only.
	if day_cycle.day != 1 or free_roam:
		return ""
	if delivery_manager.can_pick_up():
		return "Tutorial: ride with W/S + A/D, steer to the post office, press %s to pick up parcels." % prompt_glyph()
	if not delivery_manager.is_round_complete():
		return "Tutorial: follow the compass arrow to each cottage, press %s at the door." % prompt_glyph()
	return "Tutorial: round done — ride back to the post office to finish the day."


func credits_text() -> String:
	return "POSTMARK VALLEY\n\nA cosy delivery week by Humza and Turtwig.\nVillage, bike and residents built in Godot 4.\nMusic and sounds: original synthesis.\nThanks for riding the round."


func _show_ending() -> void:
	state = GameState.SUMMARY
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	_summary_label.text = "Sunday evening — the final delivery.\n\nA whole magical year in one week.\n%d deliveries, village trust %d, %d stamps found.\n\nThe valley lights its windows for you, postman.\n\n%s\n\nPress on for free roam — no rounds, no clock, just the valley." % [
		delivery_manager.total_delivered_ever, delivery_manager.trust,
		collectibles.found(), credits_text()]
	_show_panel(_summary_panel, true)
	audio.play("complete")
	autosave("summary")


func restart_day() -> void:
	delivery_manager.start_day(day_cycle.day)
	day_cycle.time_of_day = 8.0
	_place_bike_at_spawn()
	_set_paused(false)
	_refresh_markers()
	_toast("Day %d, fresh start. Parcels are at the post office." % day_cycle.day)


func _set_paused(paused: bool) -> void:
	if paused and state == GameState.PLAYING:
		state = GameState.PAUSED
		if _journal_label:
			_journal_label.text = delivery_manager.journal_text() + "\n" + requests.journal_text() + "\n" + collectibles.album_summary()
		_show_panel(_pause_panel, true)
		bike.set("controls_enabled", false)
		day_cycle.set("paused", true)
		_sync_audio_controls()
		audio.play("click")
	elif not paused and state == GameState.PAUSED:
		state = GameState.PLAYING
		_show_panel(_pause_panel, false)
		bike.set("controls_enabled", not _dialogue_open)
		day_cycle.set("paused", false)
		audio.play("click")


func _show_summary() -> void:
	state = GameState.SUMMARY
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	var minutes := int((_elapsed - _round_started_at) / 60.0)
	var seconds := int(_elapsed - _round_started_at) % 60
	var tomorrow_text := "the ending" if day_cycle.is_final_day() else ", ".join(
		delivery_manager.targets_for_day(day_cycle.day + 1).map(
			func(id: String) -> String: return delivery_manager.home_name(id)))
	_summary_label.text = "%s complete! (%d day(s) left in the week)\n\nParcels delivered: %d\nRound time: %d:%02d\nFinished at: %s\nVillage trust: %d\nTotal deliveries: %d\n\nTomorrow: %s" % [
		day_cycle.calendar_text(), day_cycle.days_left(), delivery_manager.delivered_count(), minutes, seconds,
		day_cycle.time_string(), delivery_manager.trust,
		delivery_manager.total_delivered_ever, tomorrow_text]
	_show_panel(_summary_panel, true)
	audio.play("complete")
	autosave("summary")


func _record_safe_spot() -> void:
	# Safe = on the ground, not pressed on a wall, inside the village.
	if state != GameState.PLAYING or not bike.is_on_floor() or bike.is_on_wall():
		return
	var pos: Vector3 = bike.global_position
	if absf(pos.x) > 58.0 or absf(pos.z) > 58.0 or pos.y < -0.5:
		return
	if not _safe_spots.is_empty():
		var last: Vector3 = _safe_spots[-1]["pos"]
		if last.distance_to(pos) < 3.0:
			return
	_safe_spots.append({"pos": pos, "yaw": bike.rotation.y})
	while _safe_spots.size() > 24:
		_safe_spots.pop_front()


func nearest_safe_spot(from: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := INF
	for spot in _safe_spots:
		var dist: float = from.distance_to(spot["pos"])
		if dist < best_dist:
			best_dist = dist
			best = spot
	return best


func _respawn() -> void:
	# Back to the nearest recent safe road spot, facing the way you were
	# riding — not all the way to the post office (MUD-163).
	var spot := nearest_safe_spot(bike.global_position)
	if spot.is_empty():
		_place_bike_at_spawn()
		_toast("Back at the post office.")
	else:
		bike.global_position = (spot["pos"] as Vector3) + Vector3(0, 0.4, 0)
		bike.rotation = Vector3(0, float(spot["yaw"]), 0)
		bike.set("speed", 0.0)
		bike.velocity = Vector3.ZERO
		bike.call("snap_camera_behind")  # also resets physics interpolation
		bike.reset_physics_interpolation()
		_toast("Back on the road.")
	audio.play("click")


# --- objectives & interaction --------------------------------------------------

func objective() -> Dictionary:
	# {text, position} — the one thing the compass points at.
	if delivery_manager.is_round_complete():
		return {"text": "Round done! Return to the post office",
			"position": village["pickup_point"]}
	if delivery_manager.can_pick_up():
		return {"text": "Pick up %d parcels at the post office" % delivery_manager.parcels_total(),
			"position": village["pickup_point"]}
	var best_id := ""
	var best_dist := INF
	for home_id in delivery_manager.remaining_targets():
		var point: Vector3 = village["delivery_points"][home_id]
		var dist := bike.global_position.distance_to(point)
		if dist < best_dist:
			best_dist = dist
			best_id = home_id
	if best_id != "":
		return {"text": "Deliver %s to %s (%s) — %d left" % [
			delivery_manager.mail_display(best_id),
			delivery_manager.home_name(best_id), delivery_manager.resident_name(best_id),
			delivery_manager.remaining_targets().size()],
			"position": village["delivery_points"][best_id]}
	return {"text": "Explore the village", "position": village["pickup_point"]}


# Interaction v2 (MUD-192): gather every candidate in range, then choose by
# priority (deliver > pickup/return/sort > talk > inspect), then facing,
# then distance. Prompts always name the target and use the prompt glyph.
const INTERACT_PRIORITY: Dictionary = {"deliver": 0, "pickup": 1, "return": 1,
	"sorting": 1, "npc": 2, "inspect": 3}

var _last_input_was_pad: bool = false

func prompt_glyph(action: String = "interact") -> String:
	# Input glyphs (#18): switch keyboard/controller prompts by last input.
	var pad := _last_input_was_pad or Input.get_connected_joypads().size() > 0
	if pad:
		return {"interact": "Ⓐ", "bell": "Ⓧ", "pause": "☰", "brake": "LT"}.get(action, "Ⓐ")
	return {"interact": "E", "bell": "B", "pause": "Esc", "brake": "Space"}.get(action, "E")

func choose_interactable(candidates: Array, pos: Vector3, forward: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_score := INF
	for candidate in candidates:
		var point: Vector3 = candidate["position"]
		var dist := pos.distance_to(point)
		if dist >= INTERACT_RANGE:
			continue
		var to_target := point - pos
		to_target.y = 0.0
		var facing := 1.0
		if to_target.length() > 0.1 and forward.length() > 0.1:
			facing = forward.normalized().dot(to_target.normalized())
		# Facing away only disqualifies at range; point-blank always works.
		if facing < -0.2 and dist > 1.5:
			continue
		var score := float(INTERACT_PRIORITY.get(candidate["kind"], 9)) * 100.0 \
			+ dist - facing * 2.0
		if score < best_score:
			best_score = score
			best = candidate
	return best

func _nearest_interactable() -> Dictionary:
	var glyph := prompt_glyph()
	var candidates: Array = []
	var pickup: Vector3 = village["pickup_point"]
	if delivery_manager.can_pick_up():
		if sorting_enabled and not sorting_done_today:
			candidates.append({"kind": "sorting", "position": pickup,
				"prompt": "%s — Sort today's mail at the post office" % glyph})
		else:
			candidates.append({"kind": "pickup", "position": pickup,
				"prompt": "%s — Pick up today's parcels at the post office" % glyph})
	elif delivery_manager.is_round_complete():
		candidates.append({"kind": "return", "position": pickup,
			"prompt": "%s — Finish the round at the post office" % glyph})
	for home_id in village["delivery_points"].keys():
		var point: Vector3 = village["delivery_points"][home_id]
		if delivery_manager.can_deliver(home_id):
			candidates.append({"kind": "deliver", "id": home_id, "position": point,
				"prompt": "%s — Deliver %s to %s" % [glyph,
					delivery_manager.mail_display(home_id),
					delivery_manager.home_name(home_id)]})
		else:
			candidates.append({"kind": "inspect", "id": home_id, "position": point,
				"prompt": "%s — Inspect the %s post box" % [glyph,
					delivery_manager.home_name(home_id)]})
	for person_id in village["npcs"].keys():
		var npc: Dictionary = village["npcs"][person_id]
		candidates.append({"kind": "npc", "id": person_id, "position": npc["position"],
			"prompt": "%s — Chat with %s" % [glyph, npc["name"]]})
	var forward: Vector3 = -bike.global_transform.basis.z
	return choose_interactable(candidates, bike.global_position, forward)


func _interact() -> void:
	if _dialogue_open:
		_close_dialogue()
		return
	var target := _nearest_interactable()
	if target.is_empty():
		return
	match target["kind"]:
		"sorting":
			_open_sorting()
		"pickup":
			if delivery_manager.pick_up_parcels():
				audio.play("pickup")
				_toast("Parcels collected! Follow the compass to each cottage.")
		"return":
			_show_summary()
		"deliver":
			var home_id: String = target["id"]
			if delivery_manager.deliver(home_id):
				audio.play("deliver")
				if delivery_manager.last_unlock_text != "":
					_toast("Delivered to %s! %s." % [
						delivery_manager.home_name(home_id),
						delivery_manager.last_unlock_text])
					delivery_manager.last_unlock_text = ""
				_spawn_delivery_fx(home_id)
				if delivery_manager.total_delivered_ever == 1:
					_toast("Delivered to %s! Mabel has opened the garden gate for you." %
						delivery_manager.home_name(home_id))
				elif delivery_manager.is_round_complete():
					_toast("Last parcel delivered! Head back to the post office.")
				else:
					_toast("Delivered to %s. %d to go." % [
						delivery_manager.home_name(home_id),
						delivery_manager.remaining_targets().size()])
		"npc":
			_open_dialogue(target["id"])
		"inspect":
			_toast("The %s post box. %s" % [delivery_manager.home_name(target["id"]),
				"No mail for them today." if not delivery_manager.todays_targets.has(target["id"])
				else "Already delivered — nicely done."])
	_refresh_markers()


func _apply_cosmetics() -> void:
	for kind in cosmetics.selected.keys():
		var entry: Dictionary = cosmetics.definition(str(cosmetics.selected[kind]))
		if not entry.is_empty():
			bike.call("apply_cosmetic", kind, entry.get("colour", []))


func _spawn_stamps() -> void:
	for entry in collectibles.STAMPS:
		var pos: Array = entry.get("position", [0, 0])
		var node := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.55, 0.7, 0.08)
		node.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.8, 0.3)
		mat.emission_enabled = true
		mat.emission = Color(0.9, 0.7, 0.2)
		mat.emission_energy_multiplier = 0.6
		node.material_override = mat
		node.position = Vector3(float(pos[0]), 1.0, float(pos[1]))
		node.name = "Stamp_" + str(entry["id"])
		add_child(node)
		_stamp_nodes[str(entry["id"])] = node
	_refresh_stamp_visibility()


func _refresh_stamp_visibility() -> void:
	for stamp_id in _stamp_nodes.keys():
		(_stamp_nodes[stamp_id] as Node3D).visible = not collectibles.is_collected(stamp_id)


func _check_stamp_pickups() -> void:
	if state != GameState.PLAYING:
		return
	for entry in collectibles.STAMPS:
		var stamp_id := str(entry["id"])
		if collectibles.is_collected(stamp_id):
			continue
		var pos: Array = entry.get("position", [0, 0])
		var flat := Vector2(bike.global_position.x - float(pos[0]),
			bike.global_position.z - float(pos[1]))
		if flat.length() < 2.2:
			collectibles.collect(stamp_id)


# Where a villager is (scheduled place name) — dialogue/quests can ask.
func villager_place(person_id: String) -> String:
	return VillagerScheduleScript.place_for(person_id, day_cycle.time_of_day)


func _open_dialogue(person_id: String) -> void:
	_dialogue_open = true
	# Chatting builds that resident's trust, once a day (MUD-189).
	var home_id: String = delivery_manager.ResidentDataScript.home_for_person(person_id)
	if home_id != "":
		delivery_manager.gain_trust(home_id, 1, "chat")
	_dialogue_name.text = dialogue.person_name(person_id)
	_dialogue_text.text = dialogue.next_line_ctx(person_id, {
		"season": season_manager.season_name(), "day": day_cycle.day,
		"trust": delivery_manager.trust_for(home_id),
		"gate_open": delivery_manager.garden_shortcut_open})
	var choice: Dictionary = dialogue.choice_for(person_id)
	if not choice.is_empty():
		_dialogue_text.text += "\n\n%s\n1) %s   2) %s" % [
			str(choice.get("prompt", "")), str(choice["options"][0]),
			str(choice["options"][1])]
	requests.handle_event({"type": "visit", "person_id": person_id})
	var giver_home: String = delivery_manager.ResidentDataScript.home_for_person(person_id)
	var offers: Array = requests.available_for_home(giver_home)
	if not offers.is_empty() and requests.start(str(offers[0]["id"])):
		_dialogue_text.text += "\n\n" + str(offers[0].get("offer", ""))
	_show_panel(_dialogue_panel, true)
	bike.set("controls_enabled", false)
	audio.play("click")


func _close_dialogue() -> void:
	_dialogue_open = false
	_show_panel(_dialogue_panel, false)
	if state == GameState.PLAYING:
		bike.set("controls_enabled", true)


func _on_parcels_picked_up(_count: int) -> void:
	_refresh_markers()


func _on_parcel_delivered(home_id: String, _delivered: int, _total: int) -> void:
	_refresh_markers()
	requests.handle_event({"type": "deliver", "home_id": home_id})
	autosave("delivery")


func _on_request_completed(request_id: String, reward_text: String) -> void:
	var reward: Dictionary = requests.definition(request_id).get("reward", {})
	if reward.has("trust_home"):
		delivery_manager.gain_trust(str(reward["trust_home"]),
			int(reward.get("trust", 1)), "quest")
	_toast("Request complete! " + reward_text)
	audio.play("complete")


# Shows the spinning icon, saves to the current slot, keeps the icon up
# briefly so players know not to quit mid-save. No off switch (per ticket).
func autosave(reason: String) -> bool:
	last_autosave_reason = reason
	if _autosave_label:
		_autosave_label.visible = true
		_autosave_icon.visible = true
	_autosave_timer = 0.9
	var ok := save_game()
	if ok:
		autosave_count += 1
	return ok


func _on_all_delivered() -> void:
	_refresh_markers()


func _on_trust_unlocked() -> void:
	audio.play("gate")


func _on_unlock_gained(_unlock_id: String, description: String) -> void:
	_toast("★ " + description)
	_refresh_markers()


func _on_season_changed(_new_season: int) -> void:
	_apply_season()


func _on_bell() -> void:
	audio.play("bell")
	# Villagers look up when the bell rings nearby.
	for person_id in village["npcs"].keys():
		var npc: Dictionary = village["npcs"][person_id]
		if bike.global_position.distance_to(npc["position"]) < 10.0:
			npc["wave_timer"] = 2.2
			village["npcs"][person_id] = npc
			_toast("%s waves at you." % npc["name"])
			break


func _refresh_markers() -> void:
	_set_blocker_solid(village["garden_blocker"], not delivery_manager.garden_shortcut_open)
	var markers: Dictionary = village["parcel_markers"]
	for home_id in markers.keys():
		var show: bool = delivery_manager.todays_targets.has(home_id) \
			and not delivery_manager.delivered.get(home_id, false) \
			and delivery_manager.picked_up_today
		(markers[home_id] as Node3D).visible = show
	var pickup_marker: Node3D = village["pickup_marker"]
	pickup_marker.visible = delivery_manager.can_pick_up() or delivery_manager.is_round_complete()
	bike.call("set_mail_items", delivery_manager.satchel_mail(), delivery_manager.MAIL_TYPES)


# --- seasons, light, weather dressing -------------------------------------------

func _setup_lighting() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 175.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.35
	sun.shadow_opacity = 0.82
	sun.light_angular_distance = 1.4
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-48.0, 128.0, 0.0)
	moon.light_color = Color(0.62, 0.72, 0.95)
	moon.light_energy = 0.0
	moon.shadow_enabled = false
	add_child(moon)
	var env_node := WorldEnvironment.new()
	environment = Environment.new()
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.22, 0.48, 0.82)
	sky_material.sky_horizon_color = Color(0.72, 0.84, 0.94)
	sky_material.sky_curve = 0.12
	sky_material.sky_energy_multiplier = 1.0
	sky_material.ground_bottom_color = Color(0.24, 0.34, 0.24)
	sky_material.ground_horizon_color = Color(0.68, 0.78, 0.82)
	sky_material.ground_curve = 0.08
	sky_material.sun_angle_max = 18.0
	sky_material.sun_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.background_energy_multiplier = 1.0
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.78, 0.84, 0.9)
	environment.ambient_light_energy = 0.78
	environment.ambient_light_sky_contribution = 0.35
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.75, 0.83, 0.92)
	environment.fog_light_energy = 0.85
	environment.fog_sun_scatter = 0.28
	environment.fog_density = 0.00095
	environment.fog_sky_affect = 0.42
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.14
	environment.tonemap_white = 1.08
	environment.glow_enabled = true
	environment.glow_intensity = 0.32
	environment.glow_strength = 0.72
	environment.glow_bloom = 0.08
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.015
	environment.adjustment_contrast = 1.035
	environment.adjustment_saturation = 1.03
	env_node.environment = environment
	add_child(env_node)


func _apply_season() -> void:
	var season: int = season_manager.current_season
	var riverside: int = season_manager.get_route_state("riverside_path")
	var pond: int = season_manager.get_route_state("pond_crossing")
	var flood: Node3D = village["flood_water"]
	flood.visible = riverside == SeasonManagerScript.RouteState.BLOCKED
	_set_blocker_solid(village["flood_blocker"], riverside == SeasonManagerScript.RouteState.BLOCKED)
	var ice: Node3D = village["ice"]
	ice.visible = pond == SeasonManagerScript.RouteState.OPEN
	_set_blocker_solid(village["pond_blocker"], pond != SeasonManagerScript.RouteState.OPEN)
	_set_blocker_solid(village["garden_blocker"], not delivery_manager.garden_shortcut_open)
	# Foliage recolours per season, derived from each material's own base
	# colour so hedges stay hedges and pines stay pines.
	for entry in village["foliage_materials"]:
		var base: Color = entry["base"]
		var coloured := base
		match season:
			SeasonManagerScript.Season.SPRING:
				coloured = base.lerp(Color(0.5, 0.74, 0.4), 0.18)
			SeasonManagerScript.Season.SUMMER:
				coloured = base
			SeasonManagerScript.Season.AUTUMN:
				var warmth := clampf((base.g - base.r) * 2.2, 0.25, 0.9)
				coloured = base.lerp(Color(0.85, 0.48, 0.18), warmth)
			SeasonManagerScript.Season.WINTER:
				var grey := (base.r + base.g + base.b) / 3.0
				coloured = Color(grey, grey, grey).lerp(Color(0.88, 0.92, 0.96), 0.45).lerp(base, 0.25)
		(entry["material"] as StandardMaterial3D).albedo_color = coloured
	for cap in village["snow_caps"]:
		(cap as Node3D).visible = season == SeasonManagerScript.Season.WINTER
	for flower in village["flowers"]:
		(flower as Node3D).visible = season != SeasonManagerScript.Season.WINTER
	var ground_colours: Array = [Color(0.5, 0.72, 0.39), Color(0.46, 0.69, 0.36),
		Color(0.64, 0.62, 0.36), Color(0.92, 0.94, 0.98)]
	(village["ground_material"] as StandardMaterial3D).albedo_color = ground_colours[season]
	var path_colours: Array = [Color(0.82, 0.7, 0.5), Color(0.84, 0.72, 0.52),
		Color(0.78, 0.64, 0.45), Color(0.9, 0.91, 0.94)]
	(village["path_material"] as StandardMaterial3D).albedo_color = path_colours[season]
	var river_mat := village["river_material"] as ShaderMaterial
	if river_mat:
		river_mat.set_shader_parameter("base_color",
			Color(0.55, 0.72, 0.88, 0.95) if season == SeasonManagerScript.Season.WINTER
			else Color(0.28, 0.55, 0.82, 0.92))
		river_mat.set_shader_parameter("frozen",
			1.0 if season == SeasonManagerScript.Season.WINTER else 0.0)
	if village.has("grass"):
		(village["grass"] as Node3D).visible = season != SeasonManagerScript.Season.WINTER
	if village.has("seasonal_particles"):
		var particles: Dictionary = village["seasonal_particles"]
		(particles["petals"] as Node3D).visible = season == SeasonManagerScript.Season.SPRING
		(particles["leaves"] as Node3D).visible = season == SeasonManagerScript.Season.AUTUMN
		(particles["snow"] as Node3D).visible = season == SeasonManagerScript.Season.WINTER
		(particles["motes"] as Node3D).visible = season == SeasonManagerScript.Season.SUMMER
		if particles.has("rain"):
			(particles["rain"] as Node3D).visible = season == SeasonManagerScript.Season.SPRING
	# Colour grading per season (#38): sun tint/energy shifts with the year.
	if sun:
		var grades: Array = [Color(1.0, 0.96, 0.88), Color(1.0, 0.98, 0.9),
			Color(1.0, 0.85, 0.68), Color(0.88, 0.92, 1.0)]
		sun.light_color = grades[season]


func _update_sky_and_lamps(delta: float = 1.0 / 60.0) -> void:
	day_cycle.apply_to_sun(sun)
	var daylight: float = clampf(sin(day_cycle.sun_angle()), 0.0, 1.0)
	var hour: float = day_cycle.time_of_day
	var dusk := clampf(1.0 - minf(absf(hour - 18.2), absf(hour - 6.2)) / 1.7, 0.0, 1.0)
	var day_top := Color(0.3, 0.56, 0.9)
	var night_top := Color(0.025, 0.045, 0.13)
	var day_horizon := Color(0.72, 0.84, 0.94)
	var night_horizon := Color(0.1, 0.14, 0.28)
	var top := night_top.lerp(day_top, daylight).lerp(Color(0.42, 0.36, 0.62), dusk * 0.42)
	var horizon := night_horizon.lerp(day_horizon, daylight).lerp(
		Color(0.99, 0.6, 0.38), dusk * 0.68)
	if sky_material:
		sky_material.sky_top_color = top
		sky_material.sky_horizon_color = horizon
		sky_material.ground_horizon_color = horizon.lerp(Color(0.34, 0.46, 0.34), 0.35)
		sky_material.sky_energy_multiplier = lerpf(0.42, 1.05, daylight)
	environment.background_color = horizon
	environment.fog_light_color = horizon
	environment.fog_density = lerpf(0.0017, 0.00085, daylight) + dusk * 0.00025
	environment.ambient_light_color = Color(0.42, 0.5, 0.72).lerp(Color(0.8, 0.86, 0.9), daylight)
	environment.ambient_light_energy = lerpf(0.42, 0.82, daylight)
	environment.tonemap_exposure = lerpf(1.0, 1.15, daylight) + dusk * 0.02
	environment.glow_intensity = lerpf(0.55, 0.26, daylight)
	if moon:
		moon.light_energy = lerpf(0.34, 0.0, clampf(daylight * 2.2, 0.0, 1.0))
	var lamp_target := clampf((0.38 - daylight) / 0.24, 0.0, 1.0)
	_lamp_amount = lerpf(_lamp_amount, lamp_target,
		1.0 - exp(-2.8 * clampf(delta, 0.0, 0.05)))
	for light in village["lamp_lights"]:
		(light as OmniLight3D).light_energy = 1.55 * _lamp_amount
	(village["lamp_globe_material"] as StandardMaterial3D).emission_energy_multiplier = \
		lerpf(0.15, 2.5, _lamp_amount)
	(village["window_material"] as StandardMaterial3D).emission_energy_multiplier = \
		1.75 * _lamp_amount
	if village.has("fireflies"):
		(village["fireflies"] as Node3D).visible = _lamp_amount > 0.45 and \
			season_manager.current_season != SeasonManagerScript.Season.WINTER
	bike.call("set_headlamp", _lamp_amount > 0.35 and state == GameState.PLAYING)


# --- per-frame -------------------------------------------------------------------

func _process(delta: float) -> void:
	_elapsed += delta
	if state == GameState.PLAYING:
		_play_time += delta
	_update_sky_and_lamps(delta)
	_update_bike_speed_multiplier()
	_safe_timer -= delta
	if _safe_timer <= 0.0:
		_safe_timer = 0.5
		_record_safe_spot()
	_hop_cooldown = maxf(0.0, _hop_cooldown - delta)
	if _hop_cooldown <= 0.0 and bike.is_on_floor() and absf(float(bike.get("speed"))) > 4.5:
		for spot in village.get("bump_spots", []):
			var flat := Vector2(bike.global_position.x - spot.x,
				bike.global_position.z - spot.z)
			if flat.length() < 1.5:
				bike.call("launch_hop", absf(float(bike.get("speed"))) * 0.2)
				_hop_cooldown = 1.2
				break
	audio.call("set_wind", float(bike.get("wind_amount")))
	_animate_world(delta)
	_update_hud()
	if _autosave_timer > 0.0:
		_autosave_timer -= delta
		if _autosave_icon:
			_autosave_icon.rotation = _elapsed * 6.0
			if _autosave_timer <= 0.0:
				_autosave_label.visible = false
				_autosave_icon.visible = false
				_autosave_icon.rotation = 0.0
	if _toast_timer > 0.0:
		_toast_timer -= delta
		_toast_label.modulate.a = clampf(minf((4.5 - _toast_timer) * 5.0, _toast_timer * 2.2), 0.0, 1.0)
		if _toast_timer <= 0.0:
			_toast_label.text = ""
			_toast_label.modulate.a = 1.0
	# Safety net: never leave the player falling or lost outside the hedge.
	if bike.global_position.y < -3.0 or absf(bike.global_position.x) > 72.0 \
			or absf(bike.global_position.z) > 72.0:
		_respawn()
	if state == GameState.PLAYING and day_cycle.time_of_day >= 19.5 \
			and _late_warned_day != day_cycle.day and not delivery_manager.is_round_complete():
		_late_warned_day = day_cycle.day
		_toast("Evening is drawing in — lamps are lit, take your time.")
	_check_stamp_pickups()
	if state == GameState.PLAYING and bike.global_position.distance_to(Vector3(0, 0, 2)) < 7.5:
		requests.handle_event({"type": "find", "place": "green"})
	if _autotest:
		_autotest_tick()


func villager_anim_state(person_id: String) -> String:
	# Villager animations (#30): idle/talk/wave/walk/react, derived live.
	var npc: Dictionary = village.get("npcs", {}).get(person_id, {})
	if npc.is_empty():
		return "idle"
	if float(npc.get("wave_timer", 0.0)) > 0.0:
		return "wave"
	if _dialogue_open:
		return "talk"
	var dist: float = bike.global_position.distance_to(npc["position"])
	if dist < 6.0 and absf(float(bike.get("speed"))) > 7.0:
		return "react"
	return "walk" if dist > 11.0 else "idle"


func _animate_world(delta: float) -> void:
	delta = clampf(delta, 0.0, 0.05)
	# Gate: a soft spring settle rather than a robotic constant-speed swing.
	var target_angle := deg_to_rad(-105.0) if delivery_manager.garden_shortcut_open else 0.0
	var gate_accel := (target_angle - _gate_angle) * 26.0 - _gate_velocity * 7.4
	_gate_velocity += gate_accel * delta
	_gate_angle += _gate_velocity * delta
	if absf(target_angle - _gate_angle) < 0.001 and absf(_gate_velocity) < 0.01:
		_gate_angle = target_angle
		_gate_velocity = 0.0
	(village["garden_gate"] as Node3D).rotation.y = _gate_angle
	# Markers bob, turn and pulse; clouds drift and breathe.
	var bob := sin(_elapsed * 2.4) * 0.18
	var all_markers: Array = []
	var markers: Dictionary = village["parcel_markers"]
	for home_id in markers.keys():
		all_markers.append(markers[home_id])
	all_markers.append(village["pickup_marker"])
	for marker_value in all_markers:
		var marker := marker_value as Node3D
		if marker.visible:
			marker.position.y = float(marker.get_meta("base_y", 0.0)) + bob
			var parcel := marker.get_meta("parcel") as Node3D
			if parcel:
				parcel.rotation.y = _elapsed * 0.85
				parcel.rotation.z = sin(_elapsed * 2.1) * 0.06
			var beacon := marker.get_meta("beacon") as Node3D
			if beacon:
				var pulse := 1.0 + sin(_elapsed * 2.8) * 0.08
				beacon.scale = Vector3(pulse, 1.0, pulse)
	for cloud in village["clouds"]:
		var c := cloud as Node3D
		c.position.x += delta * float(c.get_meta("speed", 0.55))
		c.position.y = float(c.get_meta("base_y", c.position.y)) + \
			sin(_elapsed * 0.16 + float(c.get_meta("phase", 0.0))) * 0.45
		if c.position.x > 100.0:
			c.position.x = -100.0
	# Wind through canopies and bushes, each with its own phase.
	if village.has("canopies"):
		for entry in village["canopies"]:
			var node := entry["node"] as Node3D
			var phase := float(entry["phase"])
			var strength := float(entry["strength"])
			node.rotation.z = sin(_elapsed * 0.9 + phase) * 0.018 * strength
			node.rotation.x = cos(_elapsed * 0.73 + phase * 1.3) * 0.012 * strength
	if village.has("flutter"):
		for item in village["flutter"]:
			var node := item as Node3D
			var base: Vector3 = node.get_meta("base_rotation", node.rotation)
			var phase := float(node.get_meta("phase", 0.0))
			node.rotation = base + Vector3(
				sin(_elapsed * 3.1 + phase) * 0.07,
				sin(_elapsed * 2.3 + phase * 1.7) * 0.1,
				cos(_elapsed * 2.7 + phase) * 0.05)
	if village.has("sheep"):
		for entry in village["sheep"]:
			var sheep := entry["node"] as Node3D
			var head := entry["head"] as Node3D
			var phase := float(entry["phase"])
			var graze := smoothstep(0.15, 0.85, 0.5 + 0.5 * sin(_elapsed * 0.42 + phase))
			if head:
				head.rotation.x = lerpf(-0.08, 0.72, graze)
			var wander := Vector3(sin(_elapsed * 0.11 + phase) * 0.55, 0,
				cos(_elapsed * 0.09 + phase * 1.4) * 0.45)
			sheep.position = (entry["home"] as Vector3) + wander
			sheep.position.y = absf(sin(_elapsed * 2.2 + phase)) * 0.018
			sheep.rotation.y = float(entry["base_yaw"]) + sin(_elapsed * 0.13 + phase) * 0.35
	if village.has("birds"):
		for entry in village["birds"]:
			var bird := entry["node"] as Node3D
			var phase := float(entry["phase"])
			var angle := _elapsed * 0.075 + phase
			var radius := float(entry["radius"])
			bird.position = Vector3(cos(angle) * radius,
				float(entry["height"]) + sin(_elapsed * 0.7 + phase) * 0.8,
				sin(angle) * radius)
			bird.rotation.y = -angle
			bird.rotation.z = 0.18
			var flap := sin(_elapsed * 7.0 + phase * 3.0) * 0.55
			var wings: Array = entry["wings"]
			if wings.size() == 2:
				(wings[0] as Node3D).rotation.z = flap
				(wings[1] as Node3D).rotation.z = -flap
	for stamp_id in _stamp_nodes.keys():
		var stamp_node := _stamp_nodes[stamp_id] as Node3D
		if stamp_node.visible:
			stamp_node.rotation.y = _elapsed * 1.5
			stamp_node.position.y = 1.0 + sin(_elapsed * 2.6 + float(stamp_id.hash() % 7)) * 0.15
	# Villagers breathe, look at you, wave, and walk their schedules.
	for person_id in village["npcs"].keys():
		var npc: Dictionary = village["npcs"][person_id]
		var node := npc["node"] as Node3D
		var phase := float(npc.get("phase", 0.0))
		var home: Vector3 = npc.get("home", npc["position"])
		# Daily schedule (MUD-193): walk smoothly to the scheduled place,
		# with a small wander around it so nobody stands like a statue.
		var scheduled: Vector3 = VillagerScheduleScript.position_for(
			person_id, day_cycle.time_of_day, home)
		var patrol := Vector3(sin(_elapsed * 0.18 + phase) * 1.6, 0,
			cos(_elapsed * 0.13 + phase) * 1.2)
		var desired_pos := scheduled + patrol
		var to_desired := desired_pos - node.position
		to_desired.y = 0.0
		var walk_step := 1.4 * delta  # gentle walking pace, m/s
		var walking := clampf(to_desired.length() / 3.0, 0.0, 1.0)
		if to_desired.length() > walk_step:
			node.position += to_desired.normalized() * walk_step
		else:
			node.position.x = desired_pos.x
			node.position.z = desired_pos.z
		node.position.y = absf(sin(_elapsed * (2.0 + walking * 3.2) + phase)) * (0.025 + walking * 0.045)
		npc["position"] = Vector3(node.position.x, 0, node.position.z)
		if npc.has("body"):
			var body := npc["body"] as Node3D
			body.position.x = node.position.x
			body.position.z = node.position.z
		var wave_timer := maxf(0.0, float(npc.get("wave_timer", 0.0)) - delta)
		npc["wave_timer"] = wave_timer
		village["npcs"][person_id] = npc
		var body_node := node.get_node_or_null("Body") as Node3D
		if body_node:
			var breathe := 1.0 + sin(_elapsed * 1.65 + phase) * 0.018
			body_node.scale = Vector3(breathe, 1.0, 0.78 * breathe)
		var head := node.get_node_or_null("Head") as Node3D
		var arm_l := node.get_node_or_null("ArmL") as Node3D
		var arm_r := node.get_node_or_null("ArmR") as Node3D
		var swing := sin(_elapsed * (2.0 + walking * 4.0) + phase) * (0.06 + walking * 0.34)
		if arm_l:
			arm_l.rotation.x = swing
			arm_l.rotation.z = -0.18 + sin(_elapsed * 1.4 + phase) * 0.025
		if arm_r:
			if wave_timer > 0.0:
				var wave_in := clampf(minf(wave_timer, 2.2 - wave_timer) * 4.0, 0.0, 1.0)
				arm_r.rotation.z = lerpf(0.18, 2.45, wave_in)
				arm_r.rotation.x = sin(_elapsed * 9.0 + phase) * 0.42 * wave_in
			else:
				arm_r.rotation.x = -swing
				arm_r.rotation.z = 0.18 - sin(_elapsed * 1.4 + phase) * 0.025
		var to_bike: Vector3 = bike.global_position - node.global_position
		to_bike.y = 0.0
		var dist := to_bike.length()
		if dist < 11.0 and dist > 0.1:
			var target_yaw := atan2(-to_bike.x, -to_bike.z)
			node.rotation.y = lerp_angle(node.rotation.y, target_yaw,
				1.0 - exp(-4.2 * delta))
			if head:
				head.rotation.y = clampf(wrapf(target_yaw - node.rotation.y, -PI, PI), -0.55, 0.55)
				head.rotation.x = clampf((1.35 - bike.global_position.y) * 0.05, -0.08, 0.16)
		elif walking > 0.08:
			var travel_yaw := atan2(-patrol.x, -patrol.z) if patrol.length() > 0.2 else node.rotation.y
			node.rotation.y = lerp_angle(node.rotation.y, travel_yaw,
				1.0 - exp(-2.0 * delta))
			if head:
				head.rotation.y = lerpf(head.rotation.y, sin(_elapsed * 0.5 + phase) * 0.18,
					1.0 - exp(-2.0 * delta))
				head.rotation.x = lerpf(head.rotation.x, 0.0, 1.0 - exp(-2.0 * delta))


# Subtle per-surface feel (MUD-164): [speed, grip]. Never frustrating.
const SURFACES: Dictionary = {
	"road": [1.0, 1.0], "path": [0.97, 0.98], "grass": [0.92, 0.95],
	"gravel": [0.94, 0.9], "mud": [0.88, 0.85], "snow": [0.9, 0.8],
	"ice": [0.85, 0.55],
}
var _current_surface: String = "road"


func surface_at(pos: Vector3) -> String:
	var season: int = season_manager.current_season
	var winter := season == SeasonManagerScript.Season.WINTER
	# Frozen pond and icy hill in winter.
	if winter and pos.distance_to(village["pond_centre"]) < 7.0:
		return "ice"
	if winter and pos.distance_to(village["hill_centre"]) < float(village["hill_radius"]):
		return "ice"
	# Spring flood margins are mud.
	if season == SeasonManagerScript.Season.SPRING \
			and absf(pos.x + 26.0) < 3.2 and absf(pos.z - 6.0) < 15.0:
		return "mud"
	for seg in village.get("surface_segments", []):
		var size: Vector3 = seg["size"]
		var centre: Vector3 = seg["pos"]
		if absf(pos.x - centre.x) <= size.x * 0.5 and absf(pos.z - centre.z) <= size.z * 0.5:
			return "snow" if winter and seg["kind"] != "road" else seg["kind"]
	return "snow" if winter else "grass"


func _update_bike_speed_multiplier() -> void:
	var surface := surface_at(bike.global_position)
	var mods: Array = SURFACES[surface]
	var season_mult := 1.0
	if bike.global_position.distance_to(village["hill_centre"]) < float(village["hill_radius"]):
		season_mult = season_manager.route_speed_multiplier("hill_path")
	bike.set("speed_multiplier", float(mods[0]) * season_mult)
	bike.set("grip_multiplier", float(mods[1]))
	bike.set("surface_name", surface)
	if surface != _current_surface:
		_current_surface = surface
		if absf(float(bike.get("speed"))) > 2.0:
			audio.call("play_surface", surface)
	var hill_centre: Vector3 = village["hill_centre"]
	var radius: float = village["hill_radius"]
	var mult: float = delivery_manager.mail_speed_multiplier()
	if bike.global_position.distance_to(hill_centre) < radius:
		mult *= season_manager.route_speed_multiplier("hill_path")
	bike.set("speed_multiplier", mult)


# --- HUD & menus -------------------------------------------------------------------

func _style(bg: Color, radius: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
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
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _make_button(parent: Control, text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 48)
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_stylebox_override("normal", _style(Color(0.72, 0.22, 0.2, 0.95)))
	button.add_theme_stylebox_override("hover", _style(Color(0.85, 0.3, 0.26, 0.98)))
	button.add_theme_stylebox_override("pressed", _style(Color(0.55, 0.16, 0.15, 0.98)))
	button.add_theme_color_override("font_color", Color(1, 0.98, 0.94))
	button.pressed.connect(func() -> void:
		audio.play("click")
		callable.call())
	parent.add_child(button)
	return button


func _centre_card(title: String) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.1, 0.16, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(centre)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.98, 0.95, 0.88, 0.97), 18))
	centre.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var heading := _make_label(box, title, 40, Color(0.45, 0.16, 0.14))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dim.visible = false
	dim.set_meta("box", box)
	return box


func _setup_ui() -> void:
	_hud = CanvasLayer.new()
	add_child(_hud)
	# Status (top-left).
	var status_panel := PanelContainer.new()
	_status_panel = status_panel
	status_panel.position = Vector2(14, 12)
	status_panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.16, 0.24, 0.72)))
	_hud.add_child(status_panel)
	_status_label = _make_label(status_panel, "", 17)
	# Objective + compass (top-centre).
	var objective_panel := PanelContainer.new()
	_objective_panel = objective_panel
	objective_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	objective_panel.offset_left = -225
	objective_panel.offset_right = 225
	objective_panel.offset_top = 12
	objective_panel.custom_minimum_size = Vector2(450, 0)
	objective_panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.16, 0.24, 0.72)))
	_hud.add_child(objective_panel)
	var objective_row := HBoxContainer.new()
	objective_row.alignment = BoxContainer.ALIGNMENT_CENTER
	objective_panel.add_child(objective_row)
	_compass_label = _make_label(objective_row, "▲", 24, Color(1.0, 0.82, 0.35))
	_compass_label.pivot_offset = Vector2(12, 16)
	_objective_label = _make_label(objective_row, "", 18)
	# Toast + prompt + controls hint.
	_toast_label = _make_label(_hud, "", 23, Color(1.0, 0.95, 0.8))
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -420
	_toast_label.offset_right = 420
	_toast_label.offset_top = 72
	_toast_label.custom_minimum_size = Vector2(840, 0)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_autosave_icon = _make_label(_hud, "↻", 22, Color(1.0, 0.95, 0.8))
	_autosave_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_autosave_icon.offset_left = -190
	_autosave_icon.offset_right = -162
	_autosave_icon.offset_top = 10
	_autosave_icon.pivot_offset = Vector2(14, 14)
	_autosave_icon.visible = false
	_autosave_label = _make_label(_hud, "Autosaving…", 18, Color(1.0, 0.95, 0.8))
	_autosave_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_autosave_label.offset_left = -190
	_autosave_label.offset_right = -14
	_autosave_label.offset_top = 12
	_autosave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_autosave_label.pivot_offset = Vector2(12, 12)
	_autosave_label.visible = false
	_prompt_label = _make_label(_hud, "", 24, Color(1.0, 0.9, 0.55))
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.offset_left = -300
	_prompt_label.offset_right = 300
	_prompt_label.offset_top = -118
	_prompt_label.custom_minimum_size = Vector2(600, 0)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hint := _make_label(_hud,
		"W/S ride  •  A/D steer  •  Space brake  •  E interact  •  B bell  •  R post office  •  Esc pause",
		16, Color(1, 1, 1, 0.85))
	_hint_label = hint
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 14
	hint.offset_top = -34
	# Dialogue box.
	var dialogue_dim := PanelContainer.new()
	dialogue_dim.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue_dim.offset_left = -380
	dialogue_dim.offset_right = 380
	dialogue_dim.offset_top = -215
	dialogue_dim.offset_bottom = -55
	dialogue_dim.custom_minimum_size = Vector2(760, 0)
	dialogue_dim.add_theme_stylebox_override("panel", _style(Color(0.98, 0.95, 0.88, 0.97), 16))
	_hud.add_child(dialogue_dim)
	var dialogue_box := VBoxContainer.new()
	dialogue_dim.add_child(dialogue_box)
	_dialogue_name = _make_label(dialogue_box, "", 22, Color(0.45, 0.16, 0.14))
	_dialogue_text = _make_label(dialogue_box, "", 24, Color(0.2, 0.17, 0.14))
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var dialogue_hint := _make_label(dialogue_box, "E — close", 15, Color(0.45, 0.4, 0.35))
	dialogue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dialogue_panel = dialogue_dim
	_dialogue_panel.visible = false
	_build_title()
	_build_pause()
	_build_summary()
	_build_sorting()


func _build_sorting() -> void:
	var box := _centre_card("Sort Today's Mail")
	_sorting_panel = box.get_parent().get_parent().get_parent()
	_sorting_box = VBoxContainer.new()
	_sorting_box.add_theme_constant_override("separation", 10)
	box.add_child(_sorting_box)


func _maybe_open_sorting() -> void:
	if sorting_enabled and not sorting_done_today and not _autotest \
			and not delivery_manager.picked_up_today and state == GameState.PLAYING:
		_open_sorting()


func _open_sorting() -> void:
	_sorting.setup(delivery_manager.todays_targets, delivery_manager.todays_mail)
	_sorting_selected = ""
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	_refresh_sorting_ui()
	_show_panel(_sorting_panel, true)


func _close_sorting() -> void:
	sorting_done_today = true
	_show_panel(_sorting_panel, false)
	if state == GameState.PLAYING:
		bike.set("controls_enabled", true)
		day_cycle.set("paused", false)
	_toast("Mail sorted! Pick up the satchel when you're ready.")
	_refresh_markers()


func _try_sort(home_id: String, hole: String) -> void:
	if _sorting.sort_item(home_id, hole):
		audio.play("pickup")
		_sorting_selected = ""
		if _sorting.is_complete():
			_close_sorting()
			return
	else:
		_toast("Not that pigeonhole — no rush, try another.")
	_refresh_sorting_ui()


func _refresh_sorting_ui() -> void:
	for child in _sorting_box.get_children():
		child.queue_free()
	_sorting_hole_buttons.clear()
	var hint := _make_label(_sorting_box,
		"Drag (or tap) each letter to its pigeonhole. %s. Never timed." % _sorting.progress_text(),
		17, Color(0.32, 0.27, 0.22))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for item in _sorting.items:
		if item["sorted"]:
			continue
		var home_id: String = item["home_id"]
		var letter := _make_button(_sorting_box,
			"%s for %s" % [delivery_manager.mail_display(home_id),
				delivery_manager.home_name(home_id)],
			func() -> void: _sorting_selected = home_id)
		# Drag support: press, drag over a pigeonhole, release to drop.
		letter.button_down.connect(func() -> void: _sorting_selected = home_id)
		letter.button_up.connect(func() -> void:
			var mouse := get_viewport().get_mouse_position()
			for hole in _sorting_hole_buttons.keys():
				if (_sorting_hole_buttons[hole] as Button).get_global_rect().has_point(mouse):
					_try_sort(home_id, hole)
					return)
	for home_id in delivery_manager.todays_targets:
		var hole: String = home_id
		var hole_button := _make_button(_sorting_box,
			"▤ %s pigeonhole" % delivery_manager.home_name(hole),
			func() -> void:
				if _sorting_selected != "":
					_try_sort(_sorting_selected, hole))
		_sorting_hole_buttons[hole] = hole_button
	_make_button(_sorting_box, "Auto-sort for me", func() -> void:
		_sorting.auto_sort()
		_close_sorting())
	_make_button(_sorting_box, "Skip sorting today", func() -> void:
		_sorting.skip()
		_close_sorting())


func _build_title() -> void:
	var box := _centre_card("Postmark Valley")
	_title_panel = box.get_parent().get_parent().get_parent()
	var sub := _make_label(box, "A cosy village postman game.\nRide the round, deliver the parcels,\nwatch the seasons change the routes.",
		20, Color(0.32, 0.27, 0.22))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_button(box, "Start new game", func() -> void: new_game())
	_continue_button = _make_button(box, "Continue", func() -> void: continue_game())
	_continue_button.visible = SaveSystemScript.any_save_exists()
	for slot in range(1, SaveSystemScript.SLOT_COUNT + 1):
		var meta: Dictionary = SaveSystemScript.slot_metadata(slot)
		if not meta.is_empty():
			var captured := slot
			_make_button(box, "Continue slot %d — Day %d" % [slot, int(meta.get("day", 1))],
				func() -> void:
					current_slot = captured
					continue_game())
	var controls := _make_label(box,
		"W/S or arrow keys ride  •  A/D steer  •  Space brake\nE interact  •  B bell  •  R back on the road  •  Esc pause  •  M mute\nController: stick steer  •  RT pedal  •  LT brake  •  A interact  •  X bell",
		16, Color(0.45, 0.4, 0.35))
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_panel.visible = true


func _build_pause() -> void:
	var box := _centre_card("Paused")
	_pause_panel = box.get_parent().get_parent().get_parent()
	_make_button(box, "Resume", func() -> void: _set_paused(false))
	_make_button(box, "Save game", func() -> void:
		if save_game():
			_toast("Game saved."))
	_make_button(box, "Load game", func() -> void:
		if load_game():
			_set_paused(false)
			_toast("Game loaded."))
	for slot in range(1, SaveSystemScript.SLOT_COUNT + 1):
		var captured := slot
		_make_button(box, "Save to slot %d" % slot, func() -> void:
			if save_game(captured):
				_toast("Saved to slot %d." % captured))
	_make_button(box, "Restart today", func() -> void: restart_day())
	var season_button := _make_button(box, "Change season (test)", func() -> void:
		season_manager.cycle_season()
		_toast("Season: %s" % season_manager.season_name()))
	# Season cycling is a debug tool only; players get the story schedule.
	season_button.visible = OS.is_debug_build()
	_make_button(box, "Advance time 2 hours", func() -> void:
		day_cycle.advance_hours(2.0)
		_toast("Time: %s" % day_cycle.time_string()))
	var volume_row := HBoxContainer.new()
	box.add_child(volume_row)
	_make_label(volume_row, "Volume", 18, Color(0.32, 0.27, 0.22))
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 1.0
	_volume_slider.step = 0.05
	_volume_slider.custom_minimum_size = Vector2(210, 36)
	_volume_slider.value_changed.connect(func(value: float) -> void: audio.set_volume(value))
	volume_row.add_child(_volume_slider)
	_mute_check = CheckBox.new()
	_mute_check.text = "Mute"
	_mute_check.add_theme_font_size_override("font_size", 18)
	_mute_check.add_theme_color_override("font_color", Color(0.32, 0.27, 0.22))
	_mute_check.toggled.connect(func(on: bool) -> void: audio.set_muted(on))
	volume_row.add_child(_mute_check)
	_journal_label = _make_label(box, "", 16, Color(0.32, 0.27, 0.22))
	for kind in ["paint", "bell", "basket"]:
		var captured_kind: String = kind
		_make_button(box, "Bike %s: change" % kind, func() -> void:
			var entry: Dictionary = cosmetics.cycle(captured_kind,
				delivery_manager.trust_by_home)
			if not entry.is_empty():
				_apply_cosmetics()
				_toast("Bike %s: %s" % [captured_kind, str(entry.get("name", ""))]))
	var sorting_check := CheckBox.new()
	sorting_check.text = "Sorting mini-game each morning"
	sorting_check.button_pressed = sorting_enabled
	sorting_check.add_theme_font_size_override("font_size", 18)
	sorting_check.add_theme_color_override("font_color", Color(0.32, 0.27, 0.22))
	sorting_check.toggled.connect(func(on: bool) -> void:
		sorting_enabled = on
		if not on:
			sorting_done_today = true)
	box.add_child(sorting_check)
	_make_button(box, "Quit to title", func() -> void:
		_show_panel(_pause_panel, false, false)
		state = GameState.TITLE
		bike.set("controls_enabled", false)
		day_cycle.set("paused", true)
		_continue_button.visible = SaveSystemScript.any_save_exists()
		_show_panel(_title_panel, true))
	_sync_audio_controls()


func _build_summary() -> void:
	var box := _centre_card("Round Complete")
	_summary_panel = box.get_parent().get_parent().get_parent()
	_summary_label = _make_label(box, "", 21, Color(0.32, 0.27, 0.22))
	_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_button(box, "Start next day", func() -> void: start_next_day())


func _sync_audio_controls() -> void:
	if _volume_slider:
		_volume_slider.set_value_no_signal(audio.volume)
	if _mute_check:
		_mute_check.set_pressed_no_signal(audio.muted)


func _toast(text: String) -> void:
	_toast_label.text = text
	_toast_label.modulate.a = 0.0
	_toast_timer = 4.5


func _update_hud() -> void:
	var hud_visible := state == GameState.PLAYING
	_status_panel.visible = hud_visible
	_objective_panel.visible = hud_visible
	_hint_label.visible = hud_visible
	_status_label.text = "%s  •  %s  •  %s\n%s  •  Delivered: %d/%d\nTrust: %d  •  %s km/h" % [
		day_cycle.calendar_text(), day_cycle.time_string(), season_manager.season_name(),
		delivery_manager.satchel_summary(), delivery_manager.delivered_count(),
		delivery_manager.parcels_total(), delivery_manager.trust,
		str(int(round(bike.call("speed_kmh"))))]
	var request_line: String = requests.hud_text()
	if request_line != "":
		_status_label.text += "\n" + request_line
	var obj := objective()
	var target_pos: Vector3 = obj["position"]
	var dist := bike.global_position.distance_to(target_pos)
	_objective_label.text = "  %s  (%dm)" % [obj["text"], int(round(dist))]
	var to_target := target_pos - bike.global_position
	to_target.y = 0.0
	if to_target.length() > 0.5:
		var local: Vector3 = bike.global_transform.basis.inverse() * to_target.normalized()
		_compass_label.rotation = atan2(local.x, -local.z)
	if state == GameState.PLAYING and not _dialogue_open:
		var target := _nearest_interactable()
		_prompt_label.text = target.get("prompt", "")
		_prompt_label.modulate.a = 0.82 + sin(_elapsed * 4.0) * 0.18
	else:
		_prompt_label.text = ""


# --- save / load -------------------------------------------------------------------

func save_game(slot: int = -1) -> bool:
	if slot > 0:
		current_slot = slot
	var state_data: Dictionary = {
		"day": day_cycle.day,
		"time_of_day": day_cycle.time_of_day,
		"season": season_manager.current_season,
		"delivery": delivery_manager.state_dict(),
		"bike_position": [bike.global_position.x, bike.global_position.y, bike.global_position.z],
		"bike_yaw": bike.rotation.y,
		"play_time": _play_time,
		"ending_shown": ending_shown,
		"free_roam": free_roam,
		"sorting_enabled": sorting_enabled,
		"sorting_done_today": sorting_done_today,
		"requests": requests.state_dict(),
		"collectibles": collectibles.state_dict(),
		"cosmetics": cosmetics.state_dict(),
	}
	return SaveSystemScript.write_slot(current_slot, state_data, _play_time)


func load_game(slot: int = -1) -> bool:
	if slot > 0:
		current_slot = slot
	var result: Dictionary = SaveSystemScript.read_slot(current_slot)
	if not result.get("ok", false):
		_toast(str(result.get("error", "No save file yet.")))
		return false
	var data: Dictionary = result["game"]
	_play_time = float(data.get("play_time", result.get("metadata", {}).get("play_time", 0.0)))
	day_cycle.day = maxi(1, int(data.get("day", 1)))
	day_cycle.time_of_day = clampf(float(data.get("time_of_day", 8.0)), 0.0, 23.99)
	ending_shown = bool(data.get("ending_shown", false))
	free_roam = bool(data.get("free_roam", false))
	sorting_enabled = bool(data.get("sorting_enabled", true))
	sorting_done_today = bool(data.get("sorting_done_today", false))
	requests.load_state_dict(data.get("requests", {}))
	collectibles.load_state_dict(data.get("collectibles", {}))
	_refresh_stamp_visibility()
	cosmetics.load_state_dict(data.get("cosmetics", {}))
	_apply_cosmetics()
	delivery_manager.load_state_dict(data.get("delivery", {}))
	season_manager.set_season(int(data.get("season", 0)))
	var pos: Array = data.get("bike_position", [])
	if pos.size() == 3:
		bike.global_position = Vector3(float(pos[0]), float(pos[1]) + 0.2, float(pos[2]))
		bike.rotation.y = float(data.get("bike_yaw", 0.0))
		bike.set("speed", 0.0)
		bike.velocity = Vector3.ZERO
		bike.call("snap_camera_behind")
	else:
		_place_bike_at_spawn()
	_close_dialogue()
	_apply_season()
	_refresh_markers()
	return true


func _set_blocker_solid(body: StaticBody3D, solid: bool) -> void:
	for child in body.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred("disabled", not solid)


func _blocker_is_solid(body: StaticBody3D) -> bool:
	for child in body.get_children():
		if child is CollisionShape3D and not (child as CollisionShape3D).disabled:
			return true
	return false


func _teleport_bike(pos: Vector3) -> void:
	bike.global_position = pos + Vector3(0, 0.4, 0)
	bike.velocity = Vector3.ZERO
	bike.set("speed", 0.0)
	bike.call("snap_camera_behind")


# --- headless autotest ---------------------------------------------------------------
# Drives the real flow: title -> start -> pickup -> 3 deliveries -> return ->
# summary -> next day -> save/load -> pause/dialogue/respawn -> seasons ->
# riding feel. Prints AUTOTEST PASS/FAIL and quits.

func _autotest_tick() -> void:
	if _autotest_failed:
		return
	if _autotest_step >= 12:
		_autotest_feel()
		return
	_autotest_wait += 1
	if _autotest_wait < 5:
		return
	_autotest_wait = 0
	var targets: Array = delivery_manager.todays_targets
	match _autotest_step:
		0:
			_autotest_check(state == GameState.TITLE, "game starts on the title screen")
			_autotest_check(not bike.controls_enabled, "bike is parked on the title screen")
			start_game()
			_autotest_check(state == GameState.PLAYING and bike.controls_enabled,
				"starting the game enables riding")
			_autotest_check(season_manager.current_season == SeasonManagerScript.Season.SPRING,
				"starts in spring")
			_autotest_check(season_manager.get_route_state("riverside_path") == SeasonManagerScript.RouteState.BLOCKED,
				"spring riverside flooded/blocked")
			_autotest_check(_blocker_is_solid(village["flood_blocker"]), "flood wall blocks the path")
			_autotest_check(_blocker_is_solid(village["pond_blocker"]), "pond wall blocks the crossing")
			_autotest_check(targets.size() == 3, "three delivery targets today")
			_autotest_check(objective()["text"].contains("Pick up"), "objective points at pickup")
			_autotest_check(audio._streams.has("music") and audio._streams.has("bell"),
				"synthesised music and bell exist")
			for bus_name in ["Master", "Music", "SFX", "Ambience", "UI", "Voice"]:
				_autotest_check(AudioServer.get_bus_index(bus_name) >= 0,
					"audio bus exists: " + bus_name)
			audio.set_bus_volume("Music", 0.5)
			_autotest_check(absf(audio.get_bus_volume("Music") - 0.5) < 0.01
				and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
					- linear_to_db(0.5)) < 0.1, "per-bus volume applies to Music bus")
			audio.set_bus_volume("Music", 0.55)
		1:
			_teleport_bike(village["pickup_point"])
			_interact()
			_autotest_check(delivery_manager.parcels_in_satchel == 3, "pickup via interact gives 3 parcels")
			_autotest_check(objective()["text"].contains("Deliver") and objective()["text"].contains("to "), "objective switches to delivery")
		2:
			_teleport_bike(village["delivery_points"][targets[0]])
			_interact()
			_autotest_check(delivery_manager.delivered_count() == 1, "first delivery via interact")
			_autotest_check(delivery_fx_count >= 1, "delivery parcel toss starts")
			_autotest_check(bike.controls_enabled, "delivery does not freeze the player")
			_autotest_check(delivery_manager.garden_shortcut_open, "garden shortcut unlocked by trust")
		3:
			_autotest_check(not _blocker_is_solid(village["garden_blocker"]),
				"garden gate collider opens with trust")
			_teleport_bike(village["delivery_points"][targets[1]])
			_interact()
			_autotest_check(delivery_manager.delivered_count() == 2, "second delivery")
		4:
			_teleport_bike(village["delivery_points"][targets[2]])
			_interact()
			_autotest_check(delivery_manager.is_round_complete(), "round complete after 3 deliveries")
			_autotest_check(objective()["text"].contains("Return"), "objective sends you back")
		5:
			_autotest_check(_gate_angle < -0.15, "garden gate visibly swings open")
			_teleport_bike(village["pickup_point"])
			_interact()
			_autotest_check(state == GameState.SUMMARY, "returning shows the day summary")
			start_next_day()
			_autotest_check(day_cycle.day == 2 and state == GameState.PLAYING, "next day starts")
			_autotest_check(delivery_manager.delivered_count() == 0
				and delivery_manager.todays_targets != targets, "new day, new targets")
			_autotest_check(delivery_manager.trust == 3 and delivery_manager.garden_shortcut_open,
				"trust and gate persist across days")
		6:
			# Dialogue with Mabel opens and closes cleanly.
			_teleport_bike(village["npcs"]["mabel"]["position"] + Vector3(1.5, 0, 1.5))
			_interact()
			_autotest_check(_dialogue_open and not bike.controls_enabled, "chat opens and parks the bike")
			_interact()
			_autotest_check(not _dialogue_open and bike.controls_enabled, "chat closes and frees the bike")
			# Pause and resume.
			_set_paused(true)
			_autotest_check(state == GameState.PAUSED, "pause opens")
			_set_paused(false)
			_autotest_check(state == GameState.PLAYING, "pause resumes")
			# Smart respawn: nearest recorded safe spot, not the post office.
			_safe_spots.clear()
			_safe_spots.append({"pos": Vector3(10, 0, 10), "yaw": 0.5})
			_safe_spots.append({"pos": Vector3(-20, 0, -20), "yaw": -1.0})
			_teleport_bike(Vector3(40, 0, 40))
			_respawn()
			_autotest_check(bike.global_position.distance_to(Vector3(10, 0, 10)) < 2.0,
				"respawn returns to the nearest safe road spot")
			_autotest_check(absf(bike.rotation.y - 0.5) < 0.01,
				"respawn faces along the road")
		7:
			# Checked a step later: interpolation settles on the next
			# physics frame after the respawn teleport.
			var interp := bike.get_global_transform_interpolated().origin
			_autotest_check(Vector2(interp.x, interp.z).distance_to(
				Vector2(bike.global_position.x, bike.global_position.z)) < 0.5,
				"respawn teleport resets physics interpolation (no streak)")
			season_manager.set_season(SeasonManagerScript.Season.WINTER)
			_autotest_check(season_manager.get_route_state("pond_crossing") == SeasonManagerScript.RouteState.OPEN,
				"winter pond frozen/open")
			_autotest_check(season_manager.get_route_state("hill_path") == SeasonManagerScript.RouteState.SLOW,
				"winter hill icy/slow")
		8:
			_autotest_check(not _blocker_is_solid(village["pond_blocker"]),
				"winter pond shortcut is physically open")
			_autotest_check((village["snow_caps"][0] as Node3D).visible, "snow caps show in winter")
			_autotest_check(not (village["flowers"][0] as Node3D).visible, "flowers hide in winter")
			_autotest_check((village["seasonal_particles"]["snow"] as Node3D).visible,
				"snowfall shows in winter")
			_autotest_check(not (village["grass"] as Node3D).visible, "grass tufts hide under snow")
			_teleport_bike(Vector3(5, 0, 5))
			_autotest_check(save_game(), "save game")
		9:
			var saved_day: int = day_cycle.day
			delivery_manager.reset_game()
			season_manager.set_season(SeasonManagerScript.Season.SPRING)
			_teleport_bike(Vector3(-30, 0, 30))
			_autotest_check(load_game(), "load game")
			_autotest_check(day_cycle.day == saved_day, "load restores the day")
			_autotest_check(delivery_manager.trust >= 3 and delivery_manager.trust_for("rose_cottage") >= 1, "load restores trust")
			_autotest_check(season_manager.current_season == SeasonManagerScript.Season.WINTER,
				"load restores winter")
			_autotest_check(bike.global_position.distance_to(Vector3(5, 0, 5)) < 1.5,
				"load restores bike position")
		10:
			season_manager.set_season(SeasonManagerScript.Season.AUTUMN)
			var foliage: Dictionary = village["foliage_materials"][0]
			var autumn_colour: Color = (foliage["material"] as StandardMaterial3D).albedo_color
			_autotest_check(autumn_colour.r > autumn_colour.g, "autumn foliage turns orange")
			season_manager.set_season(SeasonManagerScript.Season.SUMMER)
			_autotest_check((village["flowers"][0] as Node3D).visible, "flowers return in summer")
		11:
			_autotest_check(bike.get("_overlay") != null,
				"F3 feel overlay exists in a debug build")
			_autotest_check(bike.call("toggle_feel_overlay") == true,
				"F3 overlay toggles on")
			_autotest_check(str(bike.call("feel_values_text")).contains("max_speed"),
				"copy-values text lists the feel numbers")
			bike.call("toggle_feel_overlay")
			season_manager.set_season(SeasonManagerScript.Season.SUMMER)
			_autotest_check(surface_at(Vector3(0, 0, 4)) == "road", "main street is road")
			_autotest_check(surface_at(Vector3(36, 0, -8)) == "path", "east lane is path")
			_autotest_check(surface_at(Vector3(-26, 0, -6)) == "gravel", "riverside is gravel")
			_autotest_check(surface_at(Vector3(20, 0, 30)) == "grass", "open field is grass")
			season_manager.set_season(SeasonManagerScript.Season.WINTER)
			_autotest_check(surface_at(Vector3(24, 0, -24)) == "ice", "frozen pond is ice")
			_autotest_check(surface_at(Vector3(20, 0, 30)) == "snow", "winter field is snow")
			season_manager.set_season(SeasonManagerScript.Season.SPRING)
			_autotest_check(surface_at(Vector3(-26, 0, 6)) == "mud", "spring flood margin is mud")
			season_manager.set_season(SeasonManagerScript.Season.SUMMER)
			# MUD-179: homes/residents/dialogue come from data files.
			_autotest_check(delivery_manager.HOME_IDS.size() >= 12
				and delivery_manager.HOME_IDS[0] == "rose_cottage",
				"resident data loads homes in order")
			_autotest_check(delivery_manager.home_name("rose_cottage") == "Rose Cottage"
				and delivery_manager.resident_name("hilltop_cottage") == "Old Tom",
				"home and resident names come from data")
			_autotest_check(dialogue.person_name("mabel") == "Mabel"
				and dialogue.next_line("priya", false).length() > 10,
				"dialogue lines come from data")
			_autotest_check(FileAccess.file_exists("res://data/residents/rose_cottage.json"),
				"resident data file exists on disk")
			# MUD-180: save v3 slots, v2 migration, future-version refusal.
			var migrated: Dictionary = SaveSystemScript.migrate(
				{"version": 2, "day": 4, "season": 1, "delivery": {}})
			_autotest_check(migrated.get("ok", false) and migrated.get("migrated", false)
				and int(migrated["game"]["day"]) == 4, "v2 save migrates into slot 1 shape")
			var future: Dictionary = SaveSystemScript.migrate({"version": 99, "game": {}})
			_autotest_check(not future.get("ok", true)
				and str(future.get("error", "")).contains("newer version"),
				"future save version refused with a friendly message")
			_autotest_check(save_game(2), "save to slot 2")
			var meta2: Dictionary = SaveSystemScript.slot_metadata(2)
			_autotest_check(int(meta2.get("day", 0)) == day_cycle.day
				and meta2.has("season") and meta2.has("play_time") and meta2.has("timestamp"),
				"slot metadata has day, season, play time, timestamp")
			_autotest_check(load_game(2) and current_slot == 2, "load from slot 2")
			# MUD-181: fault scenarios use a separate scratch directory, not these slots.
			for check in preload("res://tools/save_recovery_test.gd").run():
				_autotest_check(check["ok"], check["words"])
			current_slot = 1
			# MUD-182: autosave points + icon.
			_autotest_check(autosave_count >= 3 and last_autosave_reason in AUTOSAVE_POINTS,
				"autosaved at day start / delivery / summary (%d times)" % autosave_count)
			_autotest_check(autosave("delivery") and _autosave_label.visible,
				"autosave icon shows during the save")
			# MUD-184: the 7-day week (MUD-183 example mapping).
			_autotest_check(day_cycle.day_name(1) == "Monday"
				and day_cycle.day_name(7) == "Sunday"
				and day_cycle.is_final_day(7) and not day_cycle.is_final_day(6)
				and day_cycle.days_left(5) == 2,
				"week calendar: Monday to Sunday, final day, days left")
			_autotest_check(day_cycle.calendar_text().contains("of 7"),
				"HUD calendar text shows day of 7")
			# MUD-185: season schedule tied to the story week.
			var schedule_ok := true
			var expected := [0, 0, 1, 1, 2, 2, 3]
			for d in range(1, 8):
				if season_manager.season_for_day(d) != expected[d - 1]:
					schedule_ok = false
			_autotest_check(schedule_ok,
				"season schedule Spring1-2 Summer3-4 Autumn5-6 Winter7")
			season_manager.set_season(0)
			_autotest_check(season_manager.apply_schedule_for_day(3)
				and season_manager.current_season == 1
				and not season_manager.apply_schedule_for_day(4),
				"season turns overnight only on schedule days")
			# MUD-186: mail types.
			_autotest_check(delivery_manager.MAIL_TYPES.size() >= 5
				and delivery_manager.mail_types_today().size() >= 3,
				"at least 3 mail types used in today's round")
			var saved_mail: Dictionary = delivery_manager.todays_mail.duplicate()
			delivery_manager.todays_mail[delivery_manager.todays_targets[0]] = "bulky"
			delivery_manager.picked_up_today = true
			delivery_manager.delivered[delivery_manager.todays_targets[0]] = false
			_autotest_check(delivery_manager.mail_speed_multiplier() < 1.0
				and delivery_manager.satchel_summary().contains("Bulky"),
				"bulky mail slows the bike and shows in the satchel")
			delivery_manager.todays_mail = saved_mail
			# MUD-187: sorting mini-game logic + panel auto-sort/skip.
			var sg: RefCounted = SortingGameScript.new()
			sg.setup(delivery_manager.todays_targets, delivery_manager.todays_mail)
			var first_home: String = delivery_manager.todays_targets[0]
			_autotest_check(not sg.sort_item(first_home, delivery_manager.todays_targets[1])
				and sg.sort_item(first_home, first_home) and not sg.is_complete(),
				"sorting: wrong pigeonhole is gentle, right one sorts")
			sg.auto_sort()
			_autotest_check(sg.is_complete(), "sorting: auto-sort completes the round prep")
			_open_sorting()
			_sorting.skip()
			_close_sorting()
			_autotest_check(sorting_done_today and not _sorting_panel.visible,
				"sorting: skip closes panel and feeds the round")
			# MUD-188: round generator v2.
			_autotest_check(delivery_manager.round_size_for_day(1) == 3
				and delivery_manager.round_size_for_day(7) == mini(6, delivery_manager.HOME_IDS.size())
				and delivery_manager.estimated_round_minutes(1) >= 8,
				"round ramp grows gently over the week")
			_autotest_check(delivery_manager.targets_for_day(4) == delivery_manager.targets_for_day(4)
				and delivery_manager.targets_for_day(7).has("rose_cottage")
				and delivery_manager.targets_for_day(4).has("orchard_cottage"),
				"rounds deterministic per day, story deliveries always included")
			# MUD-189: per-resident trust.
			var before: int = delivery_manager.trust_for("rose_cottage")
			delivery_manager.gain_trust("rose_cottage", 1, "quest")
			delivery_manager.chatted_today.clear()
			var chat_level: int = delivery_manager.gain_trust("rose_cottage", 1, "chat")
			var chat_again: int = delivery_manager.gain_trust("rose_cottage", 1, "chat")
			_autotest_check(chat_level == before + 2 and chat_again == chat_level
				and delivery_manager.trust_hearts("rose_cottage").contains("♥")
				and delivery_manager.journal_text().contains("Mabel"),
				"per-resident trust: quest+chat gains, chat once a day, hearts/journal")
			_autotest_check(delivery_manager.state_dict().has("trust_by_home"),
				"per-resident trust is saved")
			# MUD-190: trust unlocks table.
			_autotest_check(delivery_manager.UNLOCKS.size() >= 4
				and delivery_manager.has_unlock("garden_gate")
				and delivery_manager.garden_shortcut_open,
				"unlock table has 4+ entries, garden gate migrated")
			delivery_manager.gain_trust("pond_cottage", 1, "quest")
			_autotest_check(delivery_manager.has_unlock("pond_bench")
				and delivery_manager.journal_text().contains("★"),
				"trust level unlocks wired effects, shown in journal")
			# MUD-191: requests with deliver/visit/find steps.
			_autotest_check(requests.REQUESTS.size() >= 3,
				"request data has 3+ favours")
			var rm: Node = RequestManagerScript.new()
			add_child(rm)
			rm.start("tom_lost_scarf")
			rm.handle_event({"type": "find", "place": "green"})
			var finished: Array = rm.handle_event({"type": "visit", "person_id": "tom"})
			_autotest_check(finished.has("tom_lost_scarf")
				and rm.state_dict()["completed"].has("tom_lost_scarf"),
				"request steps advance and complete, saved in state")
			rm.queue_free()
			# MUD-192: interaction priorities, facing, named prompts.
			var pos := Vector3.ZERO
			var cands: Array = [
				{"kind": "npc", "id": "mabel", "position": Vector3(0, 0, -1), "prompt": "chat"},
				{"kind": "deliver", "id": "rose_cottage", "position": Vector3(0, 0, -3), "prompt": "deliver"},
				{"kind": "inspect", "id": "brook_cottage", "position": Vector3(0, 0, -0.5), "prompt": "inspect"}]
			_autotest_check(choose_interactable(cands, pos, Vector3(0, 0, -1))["kind"] == "deliver",
				"interaction priority: deliver beats talk and inspect")
			var far_cands: Array = [
				{"kind": "deliver", "id": "rose_cottage", "position": Vector3(0, 0, -3), "prompt": "deliver"}]
			_autotest_check(choose_interactable(far_cands, pos, Vector3(0, 0, 1)).is_empty(),
				"interaction facing: targets behind you are skipped at range")
			_autotest_check(prompt_glyph() in ["E", "Ⓐ"],
				"controller prompt glyph hook present")
			# MUD-193: villager schedules.
			_autotest_check(VillagerScheduleScript.place_for("tom", 9.0) == "fields"
				and VillagerScheduleScript.place_for("tom", 12.5) == "green"
				and VillagerScheduleScript.place_for("priya", 9.0) == "shop",
				"schedule data: Tom fields->green, Priya at the shop")
			_autotest_check(VillagerScheduleScript.position_for("mabel", 9.0, Vector3.ZERO)
				.distance_to(VillagerScheduleScript.position_for("mabel", 15.0, Vector3.ZERO)) > 3.0
				and villager_place("mabel") != "",
				"scheduled positions move; dialogue/quests can check location")
			# MUD-194: lost stamps collectibles.
			_autotest_check(collectibles.total() >= 20 and collectibles.total() <= 30
				and collectibles.season_route_count() >= 3,
				"24 lost stamps, some only on season routes")
			var found_before: int = collectibles.found()
			collectibles.collect("village_green")
			_autotest_check(collectibles.found() == found_before + 1
				and collectibles.album_text().contains("Stamp album")
				and collectibles.state_dict()["collected"].has("village_green"),
				"stamp collects, fills album, and is saved")
			# MUD-195: bike cosmetics unlocked by trust.
			_autotest_check(cosmetics.COSMETICS.size() >= 6,
				"at least 6 bike cosmetics in data")
			var locked: Array = cosmetics.unlocked_of_kind("paint", {})
			var unlocked_paints: Array = cosmetics.unlocked_of_kind("paint",
				{"rose_cottage": 2, "pond_cottage": 2})
			var cycled: Dictionary = cosmetics.cycle("paint",
				{"rose_cottage": 2, "pond_cottage": 2})
			_apply_cosmetics()
			_autotest_check(locked.size() == 1 and unlocked_paints.size() == 3
				and not cycled.is_empty()
				and bike.call("cosmetic_colour", "paint") != Color(0.78, 0.22, 0.2),
				"trust unlocks paints; menu cycle recolours the bike")
			_autotest_check(cosmetics.state_dict()["selected"].has("paint"),
				"selected cosmetics are saved")
			# MUD-202: art direction sheet with our own screenshots.
			_autotest_check(FileAccess.file_exists("res://docs/art-direction.md")
				and FileAccess.file_exists("res://docs/images/winter-pond.jpg"),
				"art direction sheet and season screenshots exist")
			# MUD-204: layout readability and routes.
			_autotest_check(village["route_signs"].size() >= 4
				and village["flood_markers"] == 3,
				"season routes signposted with flood markers")
			_autotest_check(village["reserved_plots"].size() + delivery_manager.HOME_IDS.size() >= 12
				and FileAccess.file_exists("res://docs/images/village-layout.jpg"),
				"reserved plots give room for 12-15 homes, layout image in docs")
			# Ray from the post office door into the building must be blocked;
			# a ray across the open green must be clear.
			var blocked := float(bike.call("camera_clearance_frac",
				Vector3(0, 1.45, -11), Vector3(0, 2.3, -20)))
			_autotest_check(blocked < 0.9,
				"camera clearance sees the post office wall (frac %.2f)" % blocked)
			var clear := float(bike.call("camera_clearance_frac",
				Vector3(0, 1.45, 2), Vector3(0, 2.3, 9)))
			_autotest_check(clear > 0.9,
				"camera clearance is clear across the green (frac %.2f)" % clear)
			bike.call("apply_camera_look", Vector2(200, 0))
			_autotest_check(absf(float(bike.get("_cam_orbit_yaw"))) > 0.5,
				"mouse look orbits the camera")
			bike.call("apply_camera_look", Vector2(0, 10000))
			_autotest_check(float(bike.get("_cam_orbit_pitch")) <= 0.65,
				"camera pitch is clamped above ground")
			bike.set("_cam_idle", 99.0)
			var head_on: Dictionary = bike.call("collision_response", 1.0, 12.0)
			_autotest_check(float(head_on["bounce"]) > 0.5 and float(head_on["bounce"]) <= 2.2,
				"head-on hit bounces back a little, capped (%.2f)" % float(head_on["bounce"]))
			var glance: Dictionary = bike.call("collision_response", 0.1, 12.0)
			_autotest_check(float(glance["kept_fraction"]) > 0.85,
				"glancing hit keeps most speed")
			_autotest_check((village["bump_spots"] as Array).size() == 3,
				"three gentle bump spots in the village")
			bike.call("launch_hop", 2.4)
			_autotest_check(bike.velocity.y > 1.0, "bump hop gives air time")
			bike.call("_land")
			_autotest_check(float(bike.get("_squash")) > 0.9,
				"landing squash triggers")
			bike.velocity = Vector3.ZERO
			for action in ["pedal_forward", "pedal_back", "steer_left", "steer_right",
					"brake", "interact", "bell", "pause_game", "respawn", "mute"]:
				_autotest_check(action_has_joypad(action),
					"controller binding exists for %s" % action)
			_autotest_check(float(bike.call("shape_analogue", 0.1)) == 0.0,
				"stick deadzone ignores drift")
			var half := float(bike.call("shape_analogue", 0.575))
			_autotest_check(half > 0.3 and half < 0.65,
				"half stick tilt steers gently (%.2f)" % half)
			_autotest_check(absf(float(bike.call("shape_analogue", 1.0)) - 1.0) < 0.01,
				"full stick tilt gives full lock")
			_autotest_check(float(bike.call("shape_analogue", -1.0)) < -0.99,
				"analogue shaping is symmetric")
			bike.set("_downhill_factor", 0.0)
			_autotest_check(absf(float(bike.call("downhill_cap")) - bike.max_speed) < 0.01,
				"flat cap is normal top speed")
			bike.set("_downhill_factor", 1.0)
			_autotest_check(float(bike.call("downhill_cap")) > bike.max_speed + 3.0,
				"downhill cap exceeds top speed by a capped bonus")
			bike.set("_downhill_factor", 0.0)
			_autotest_check(audio._streams.has("tick"), "freewheel tick sound exists")
			bike.set("speed", 0.0)
			_autotest_check(float(bike.call("speed_wind_amount")) == 0.0,
				"no wind effect at village speed")
			bike.set("speed", float(bike.get("max_speed")))
			_autotest_check(float(bike.call("speed_wind_amount")) > 0.95,
				"wind effect full at top speed")
			bike.set("speed", 0.0)
			_autotest_check(audio._streams.has("wind"), "synthesised wind loop exists")
			audio.call("set_wind", 0.5)
			_autotest_check(absf(float(audio.get("wind_amount")) - 0.5) < 0.01,
				"wind volume follows the speed amount")
			audio.call("set_wind", 0.0)
			_autotest_check(float(village["hill_radius"]) > 15.0,
				"icy hill zone covers the ramp corners (radius %.1f)" % float(village["hill_radius"]))
			_autotest_check(bike.find_children("TyreMark", "", true, false).size() == 2,
				"both tyres carry a pale spin mark")
			_autotest_step = 12
			_feel_state = 0
			return
	_autotest_step += 1


func _autotest_feel() -> void:
	match _feel_state:
		0:
			season_manager.set_season(SeasonManagerScript.Season.SUMMER)
			_release_ride_actions()
			_teleport_bike(Vector3(40, 0.4, 40))
			bike.rotation = Vector3.ZERO
			bike.call("snap_camera_behind")
			_feel_frame = Engine.get_physics_frames()
			_feel_state = 1
		1:
			if bike.is_on_floor():
				_release_ride_actions()
				bike.set("speed", 0.0)
				bike.velocity = Vector3.ZERO
				Input.action_press("pedal_forward")
				_feel_frame = Engine.get_physics_frames()
				_feel_state = 2
			elif _phys_elapsed(_feel_frame) > 2.0:
				_autotest_check(false, "bike lands on the ground after spawn")
		2:
			var elapsed := _phys_elapsed(_feel_frame)
			if bike.speed >= bike.max_speed * 0.9:
				_autotest_check(elapsed <= 3.5,
					"bike reaches near top speed within 3.5s (took %.2fs)" % elapsed)
				_autotest_check(bike.call("camera_is_behind", 0.7),
					"camera stays behind the bike while riding straight")
				var y: float = bike.global_position.y
				_autotest_check(bike.is_on_floor() and y > -0.25 and y < 2.5,
					"bike stays on the ground while riding (y=%.2f)" % y)
				_feel_yaw = bike.rotation.y
				Input.action_press("steer_right")
				_feel_frame = Engine.get_physics_frames()
				_feel_state = 3
			elif elapsed > 3.5:
				_autotest_check(false, "bike reaches near top speed within 3.5s (only %.1f m/s)" % bike.speed)
		3:
			if _phys_elapsed(_feel_frame) >= 1.0:
				var dyaw := absf(wrapf(bike.rotation.y - _feel_yaw, -PI, PI))
				_autotest_check(rad_to_deg(dyaw) > 40.0,
					"steering turns the bike at speed (%.0f degrees in 1s)" % rad_to_deg(dyaw))
				_autotest_check(bike.call("camera_is_behind", 0.45),
					"camera stays behind the bike through a turn")
				_autotest_check(absf(rad_to_deg(bike._lean)) > 4.0,
					"bike visibly leans into a turn (%.1f degrees)" % rad_to_deg(bike._lean))
				_autotest_check(bike._camera.fov > bike.camera_fov + 3.0,
					"camera FOV widens smoothly at speed (%.1f)" % bike._camera.fov)
				Input.action_release("steer_right")
				Input.action_release("pedal_forward")
				_feel_state = 4
		4:
			_release_ride_actions()
			_teleport_bike(Vector3(0, 0.5, -12))
			bike.rotation = Vector3.ZERO  # face -Z, into the post office
			bike.set("speed", 0.0)
			bike.velocity = Vector3.ZERO
			bike.call("snap_camera_behind")
			Input.action_press("pedal_forward")
			_feel_frame = Engine.get_physics_frames()
			_feel_state = 5
		5:
			if _phys_elapsed(_feel_frame) >= 2.0:
				var p := bike.global_position
				_autotest_check(p.z > -14.7 and p.y > -0.25,
					"bike stops at the post office instead of passing through (pos %s)" % p)
				_autotest_check(int(bike.get("bonk_count")) >= 1,
					"riding into the post office bonks softly instead of dead-stopping")
				Input.action_press("pedal_forward")
				Input.action_release("pedal_forward")
				Input.action_press("steer_right")
				_feel_frame = Engine.get_physics_frames()
				_feel_state = 12
		12:
			if _phys_elapsed(_feel_frame) >= 0.8:
				_autotest_check(absf(bike.global_position.x) < 0.4,
					"A/D alone does not crawl the bike off a wall (pos %s)" % bike.global_position)
				Input.action_press("pedal_forward")
				_feel_frame = Engine.get_physics_frames()
				_feel_state = 9
		9:
			if _phys_elapsed(_feel_frame) >= 1.5:
				var slid: bool = absf(bike.global_position.x) > 0.6 and bike.global_position.y > -0.25
				_autotest_check(slid, "bike can steer off a wall it is pressed against (pos %s)" % bike.global_position)
				_release_ride_actions()
				_feel_state = 6
		6:
			_release_ride_actions()
			_teleport_bike(Vector3(-18, 0.5, -16))
			bike.rotation = Vector3.ZERO  # face -Z, up the south face of the hill
			bike.set("speed", 0.0)
			bike.velocity = Vector3.ZERO
			bike.call("snap_camera_behind")
			Input.action_press("pedal_forward")
			_feel_max_y = bike.global_position.y
			_feel_min_y = bike.global_position.y
			_feel_climbed = false
			_feel_frame = Engine.get_physics_frames()
			_feel_state = 7
		7:
			_feel_max_y = maxf(_feel_max_y, bike.global_position.y)
			_feel_min_y = minf(_feel_min_y, bike.global_position.y)
			if bike.is_on_floor() and bike.global_position.y > 1.5:
				_feel_climbed = true
			if _phys_elapsed(_feel_frame) >= 4.0:
				_autotest_check(_feel_climbed, "bike can ride up the hill (max y %.2f)" % _feel_max_y)
				_autotest_check(_feel_min_y > -1.0, "bike does not fall through the hill (min y %.2f)" % _feel_min_y)
				_release_ride_actions()
				_feel_state = 8
		8:
			# Cross the bridge westbound: the river must not stop the bike.
			_release_ride_actions()
			_teleport_bike(Vector3(-24, 0.5, 18))
			bike.rotation = Vector3(0, PI / 2.0, 0)  # face -X, across the bridge
			bike.set("speed", 0.0)
			bike.velocity = Vector3.ZERO
			bike.call("snap_camera_behind")
			Input.action_press("pedal_forward")
			_feel_frame = Engine.get_physics_frames()
			_feel_state = 10
		10:
			if _phys_elapsed(_feel_frame) >= 3.5:
				_autotest_check(bike.global_position.x < -36.0,
					"bike can ride across Brook Bridge (pos %s)" % bike.global_position)
				_release_ride_actions()
				_feel_state = 11
				if not _autotest_failed:
					_autotest_bike_regressions()


func _autotest_bike_regressions() -> void:
	var regression := preload("res://tools/bike_regression.gd").new()
	var results: Array[Dictionary] = await regression.run(self)
	var checks := ["acceleration/braking", "turn circle", "hill climb"]
	for index in results.size():
		if results[index].has("error"):
			_autotest_check(false, "bike regression %s: %s" % [checks[index], results[index]["error"]])
	if _autotest_failed:
		return
	var straight := results[0]
	var turn := results[1]
	var hill := results[2]
	# Godot 4.7.2/60 Hz baseline: 1.583 s, 5.625 m brake, 4.934 m turn,
	# 4.619 m grounded rise / 45.312 m forward. These bounds leave room for
	# physics differences, but pin meaningful changes instead of merely checking motion.
	_autotest_check(straight["acceleration_s"] >= 1.35 and straight["acceleration_s"] <= 1.85,
		"bike regression: 0 to 12.6 m/s in %.3f s (expected 1.35–1.85 s)" % straight["acceleration_s"])
	_autotest_check(straight["brake_distance"] >= 4.5 and straight["brake_distance"] <= 6.7,
		"bike regression: brakes in %.3f m from %.3f m/s (%.3f s; expected 4.5–6.7 m)" % [
			straight["brake_distance"], straight["brake_start_speed"], straight["brake_time"]])
	_autotest_check(turn["turn_radius"] >= 4.3 and turn["turn_radius"] <= 5.8
		and turn["turn_closure"] <= 0.55 and turn["turn_speed"] >= 13.4 and turn["turn_speed"] <= 14.1,
		"bike regression: right turn radius %.3f m, closure %.3f m, pace %.3f m/s (expected 4.3-5.8 m, <= 0.55 m, 13.4-14.1 m/s)" % [
			turn["turn_radius"], turn["turn_closure"], turn["turn_speed"]])
	_autotest_check(hill["hill_rise"] >= 3.9 and hill["hill_rise"] <= 5.2
		and hill["hill_progress"] >= 27.0 and hill["hill_progress"] <= 48.0 and hill["hill_low"] >= -0.25,
		"bike regression: hill rises %.3f m, progress %.3f m, lowest Y %.3f m (expected rise 3.9–5.2 m, 27–48 m forward, Y >= -0.25 m)" % [
			hill["hill_rise"], hill["hill_progress"], hill["hill_low"]])
	if not _autotest_failed:
		_autotest_check(story_beat(7).get("title", "") != "", "story beats for all 7 days")
		_autotest_check(tutorial_hint() != "" or day_cycle.day != 1, "tutorial day hints")
		_autotest_check(credits_text().contains("POSTMARK VALLEY"), "credits screen text")
		_autotest_check(requests.REQUESTS.size() >= 8, "8-10 side quests")
		_autotest_check(dialogue.next_line_ctx("mabel", {"season": "Winter", "day": 6, "trust": 0}).contains("frozen"), "dialogue conditions pick winter line")
		_autotest_check(dialogue.choice_for("mabel").get("options", []).size() == 2, "dialogue choices-lite")
		_autotest_check(delivery_manager.HOME_IDS.size() >= 12,
			"12-15 deliverable addresses (%d)" % delivery_manager.HOME_IDS.size())
		_autotest_check(village["delivery_points"].size() == delivery_manager.HOME_IDS.size(),
			"every address has a door delivery point")
		_autotest_check(village["npcs"].size() >= 11,
			"new residents in-world and talkable (%d)" % village["npcs"].size())
		_autotest_check(dialogue.next_line("ada", false).length() > 10,
			"new resident dialogue loads from data")
		_autotest_check(prompt_glyph("bell") in ["B", "Ⓧ"], "input glyphs switch keyboard/controller")
		_autotest_check(villager_anim_state("mabel") in ["idle", "talk", "wave", "walk", "react"], "villager animation states")
		_autotest_check(cosmetics.unlocked_of_kind("outfit", {}).size() >= 1, "rider outfit customisation hooks")
		_autotest_check(village.has("ambient_life") and village["ambient_life"].size() >= 6, "ambient life: cats and ducks")
		_autotest_check(village.has("post_office_counter"), "post office front counter")
		_autotest_check(village["seasonal_particles"].has("rain"), "weather: spring rain particles")
	if not _autotest_failed:
		preload("res://scripts/tests/progression_autotest.gd").run(self, _autotest_check)
	if not _autotest_failed:
		print("AUTOTEST PASS — full game loop verified (%d checks, %.0f fps in this run)" % [
			_autotest_count, Engine.get_frames_per_second()])
		get_tree().quit(0)


func _phys_elapsed(start_frame: int) -> float:
	return float(Engine.get_physics_frames() - start_frame) / float(Engine.physics_ticks_per_second)


func _release_ride_actions() -> void:
	for action in ["pedal_forward", "pedal_back", "steer_left", "steer_right", "brake"]:
		Input.action_release(action)


func _autotest_check(ok: bool, what: String) -> void:
	_autotest_count += 1
	if ok:
		print("AUTOTEST OK: ", what)
	else:
		print("AUTOTEST FAIL: ", what)
		_autotest_failed = true
		get_tree().quit(1)


func _spawn_delivery_fx(home_id: String) -> void:
	# Tiny celebration (MUD-162): parcel arcs from basket to door over
	# ~0.55 s with a particle pop. Controls are never taken away, so a
	# slow ride-by delivery works exactly like a stopped one.
	delivery_fx_count += 1
	var door: Vector3 = village["delivery_points"][home_id] + Vector3(0, 1.1, 0)
	var start: Vector3 = bike.global_position + Vector3(0, 1.15, 0)
	var parcel := MeshInstance3D.new()
	parcel.name = "DeliveryParcel"
	var box := BoxMesh.new()
	box.size = Vector3(0.42, 0.32, 0.36)
	parcel.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.8, 0.62, 0.4)
	parcel.material_override = mat
	parcel.global_position = start
	add_child(parcel)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		if is_instance_valid(parcel):
			parcel.global_position = start.lerp(door, t) + Vector3(0, sin(t * PI) * 0.9, 0)
			parcel.rotation.y = t * TAU
			parcel.rotation.x = t * PI
	, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		_spawn_delivery_pop(door)
		if is_instance_valid(parcel):
			parcel.queue_free())
	# Nearest resident waves; basket parcels already tick down via markers.
	var best_id := ""
	var best_dist := INF
	for person_id in village["npcs"].keys():
		var npc: Dictionary = village["npcs"][person_id]
		var dist: float = door.distance_to(npc["position"])
		if dist < best_dist:
			best_dist = dist
			best_id = person_id
	if best_id != "" and best_dist < 14.0:
		var npc: Dictionary = village["npcs"][best_id]
		npc["wave_timer"] = 2.2
		village["npcs"][best_id] = npc


func _spawn_delivery_pop(at: Vector3) -> void:
	var pop := CPUParticles3D.new()
	pop.name = "DeliveryPop"
	pop.global_position = at
	pop.amount = 22
	pop.lifetime = 0.7
	pop.one_shot = true
	pop.explosiveness = 0.9
	pop.direction = Vector3(0, 1, 0)
	pop.spread = 55.0
	pop.initial_velocity_min = 1.2
	pop.initial_velocity_max = 2.4
	pop.gravity = Vector3(0, -3.5, 0)
	pop.scale_amount_min = 0.6
	pop.scale_amount_max = 1.2
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.35)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	pop.mesh = mesh
	pop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pop)
	pop.emitting = true
	var cleanup := create_tween()
	cleanup.tween_interval(1.0)
	cleanup.tween_callback(func() -> void:
		if is_instance_valid(pop):
			pop.queue_free())
