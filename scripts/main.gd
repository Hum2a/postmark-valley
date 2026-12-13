# Main — Postmark Valley game flow.
# Title -> daily parcel round -> return to post office -> day summary ->
# next day. Seasons change the routes; villagers chat; trust opens the
# garden gate. Run with `-- --autotest` for a headless check of the loop.
extends Node3D

const SAVE_PATH: String = "user://savegame.json"
const SETTINGS_PATH: String = "user://settings.json"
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
const UiTheme: Theme = preload("res://assets/ui/theme.tres")
const QualityPresetsScript := preload("res://scripts/quality_presets.gd")
const InputBindingsScript := preload("res://scripts/input_bindings.gd")
const MenuFocusScript := preload("res://scripts/menu_focus.gd")
const MapScreenScript := preload("res://scripts/map_screen.gd")
const JournalScript := preload("res://scripts/journal.gd")
const AccessibilityScript := preload("res://scripts/accessibility.gd")
const UiScalingScript := preload("res://scripts/ui_scaling.gd")
const PhotoModeScript := preload("res://scripts/photo_mode.gd")
const LodScript := preload("res://scripts/lod.gd")
const DisplayHandlingScript := preload("res://scripts/display_handling.gd")
const SteamDeckScript := preload("res://scripts/steam_deck.gd")
const SteamManagerScript := preload("res://scripts/steam_manager.gd")
const AchievementsScript := preload("res://scripts/achievements.gd")
const SaveCloudScript := preload("res://scripts/save_cloud.gd")
const RichPresenceScript := preload("res://scripts/rich_presence.gd")
const DemoModeScript := preload("res://scripts/demo_mode.gd")
const CameraPathScript := preload("res://scripts/camera_path.gd")
const LogCaptureScript := preload("res://scripts/log_capture.gd")
const AnalyticsOptInScript := preload("res://scripts/analytics_opt_in.gd")

enum GameState { TITLE, PLAYING, PAUSED, SUMMARY }

var season_manager: Node
var delivery_manager: Node
var day_cycle: Node
var dialogue: Node
var audio: Node
var steam: Node
var achievements: Node
var rich_presence: Node
var analytics: Node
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
var _menu_buttons: Dictionary = {}
var _settings_panel: Control
var _settings_box: VBoxContainer
var _credits_panel: Control
var _confirm_panel: Control
var _confirm_label: Label
var _confirm_action: Callable
var _panel_return: Control
var _volume_slider: HSlider
var _mute_check: CheckBox
var _dialogue_open: bool = false
var _positional_audio: Array = []
var _title_camera: Camera3D
var _title_angle: float = 0.6
var current_quality: String = "Medium"
var settings: Dictionary = {}
var _graphics_controls: Dictionary = {}
var _bus_sliders: Dictionary = {}
var _clock_panel: PanelContainer
var _clock_label: Label
var _hud_hidden: bool = false
var _dialogue_portrait: Label
var _dialogue_full_text: String = ""
var _dialogue_chars: float = 0.0
var _trust_at_day_start: int = 0
var _summary_stamps: Label
const DIALOGUE_COLOURS: Dictionary = {"mabel": Color(0.72, 0.35, 0.45),
	"tom": Color(0.35, 0.5, 0.38), "priya": Color(0.85, 0.55, 0.2)}
var _round_started_at: float = 0.0
var _elapsed: float = 0.0
var _gate_angle: float = 0.0
var _late_warned_day: int = -1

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
	print(LogCaptureScript.version_banner(SaveCloudScript.GAME_VERSION))
	_build_started_msec = Time.get_ticks_msec()
	_show_loading_overlay()
	seed(20261212)
	_setup_input()
	season_manager = SeasonManagerScript.new()
	delivery_manager = DeliveryManagerScript.new()
	day_cycle = DayCycleScript.new()
	dialogue = DialogueScript.new()
	audio = AudioManagerScript.new()
	steam = SteamManagerScript.new()
	achievements = AchievementsScript.new()
	rich_presence = RichPresenceScript.new()
	analytics = AnalyticsOptInScript.new()
	for node in [season_manager, delivery_manager, day_cycle, dialogue, audio, steam, achievements, rich_presence, analytics]:
		add_child(node)
	_setup_lighting()
	var builder := VillageBuilderScript.new()
	add_child(builder)
	village = builder.build(self)
	LodScript.apply(get_node("Village"))  # visibility ranges (#78)
	bike = BIKE_SCENE.instantiate()
	bike.name = "PlayerBike"
	add_child(bike)
	_place_bike_at_spawn()
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	_setup_title_camera()
	_setup_positional_audio()
	_load_settings()
	settings = SteamDeckScript.apply_first_run_defaults(settings,
		{"SteamDeck": OS.get_environment("SteamDeck")},
		DisplayServer.screen_get_size() if DisplayServer.get_name() != "headless" else Vector2i.ZERO,
		OS.get_name())
	if typeof(settings.get("bindings", null)) == TYPE_DICTIONARY:
		InputBindingsScript.apply_saved(settings["bindings"])
	_setup_ui()
	_apply_graphics_settings()
	_hud_hidden = bool(settings.get("hud_hidden", false))
	_apply_camera_settings()
	_apply_accessibility()
	_restore_window()
	achievements.setup(steam)
	rich_presence.setup(steam)
	analytics.set_consent(bool(settings.get("analytics_consent", false)))
	analytics.record("session_start", {"version": SaveCloudScript.GAME_VERSION, "os": OS.get_name()})
	steam.overlay_toggled.connect(_on_overlay_toggled)
	_update_rich_presence("title")
	achievements.unlocked.connect(func(_id: String, display: String) -> void:
		_toast("Achievement unlocked: %s" % display))
	season_manager.season_changed.connect(_on_season_changed)
	delivery_manager.parcels_picked_up.connect(_on_parcels_picked_up)
	delivery_manager.parcel_delivered.connect(_on_parcel_delivered)
	delivery_manager.all_delivered.connect(_on_all_delivered)
	delivery_manager.trust_unlocked.connect(_on_trust_unlocked)
	bike.bell_rung.connect(_on_bell)
	_apply_season()
	_refresh_markers()
	_autotest = "--autotest" in OS.get_cmdline_user_args() or "--autotest" in OS.get_cmdline_args()
	_finish_loading()
	if _autotest:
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
		# Controller navigation (#63): focus the first control, deferred so
		# the panel is in the tree and laid out.
		MenuFocusScript.wire_and_focus.call_deferred(panel)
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
	bike.global_position = Vector3(0, 0.4, -8.5)
	bike.rotation = Vector3.ZERO  # face the post office and its parcels
	bike.set("speed", 0.0)
	bike.velocity = Vector3.ZERO
	if bike.has_method("snap_camera_behind"):
		bike.call("snap_camera_behind")


# --- input -------------------------------------------------------------------

func _setup_input() -> void:
	# Defaults (keyboard + controller) live in input_bindings.gd; the
	# player's saved rebindings are layered on in _ready (#62).
	InputBindingsScript.apply_defaults()
	MenuFocusScript.ensure_ui_actions()


func _add_keys(action_name: String, keys: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for keycode in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		InputMap.action_add_event(action_name, ev)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _rebinding_action == "":
		if _settings_panel and _settings_panel.visible:
			_close_settings()
			return
		if _journal_open:
			_close_journal()
			return
		if _map_open:
			_close_map()
			return
		if _dialogue_open:
			_close_dialogue()
			return
		if state == GameState.PAUSED:
			_set_paused(false)
			return
	if _rebinding_action != "":
		_capture_rebind(event)
		return
	if event.is_action_pressed("hide_hud"):
		set_hud_hidden(not _hud_hidden)
		return
	if event.is_action_pressed("mute"):
		var now_muted: bool = audio.toggle_muted()
		_sync_audio_controls()
		_toast("Sound off" if now_muted else "Sound on")
		return
	if event.is_action_pressed("photo_mode") and state == GameState.PLAYING:
		if _photo_mode and _photo_mode.active:
			_exit_photo_mode()
		else:
			_enter_photo_mode()
		return
	if _photo_mode and _photo_mode.active:
		if event is InputEventKey and (event as InputEventKey).pressed:
			match (event as InputEventKey).physical_keycode:
				KEY_F:
					_photo_hint.text = "Filter: %s   Enter save photo   F2/Esc exit" % _photo_mode.cycle_filter()
				KEY_ENTER, KEY_KP_ENTER:
					var path: String = _photo_mode.capture(get_viewport())
					if path != "":
						achievements.unlock("PHOTOGRAPHER")
					_photo_hint.text = "Saved %s   F2/Esc exit" % path if path != "" else "Could not save photo"
				KEY_K:
					var pose: Dictionary = _photo_mode.camera_pose()
					var count: int = _camera_path.add_keyframe(
						pose["position"], pose["yaw"], pose["pitch"])
					_photo_hint.text = "Keyframe %d recorded — K add, P play path, C clear, F2/Esc exit" % count
				KEY_P:
					if _camera_path.keyframes.size() >= 2:
						_path_playing = true
						_path_time = 0.0
						_photo_hint.text = "Playing camera path (%.0fs) — clean HUD, record now" % _camera_path.duration()
					else:
						_photo_hint.text = "Record at least 2 keyframes with K first"
				KEY_C:
					_camera_path.clear()
					_path_playing = false
					_photo_hint.text = "Camera path cleared — K records a keyframe"
				KEY_ESCAPE:
					_exit_photo_mode()
		return
	match state:
		GameState.TITLE:
			if event.is_action_pressed("interact"):
				start_game()
		GameState.PLAYING:
			if event.is_action_pressed("open_map"):
				if _map_open:
					_close_map()
				else:
					_open_map()
			elif event.is_action_pressed("pedal_forward") and bool(_accessibility().get("pedal_toggle", false)):
				_auto_pedal = not _auto_pedal
				_toast("Auto-pedal on" if _auto_pedal else "Auto-pedal off")
			elif event.is_action_pressed("open_journal"):
				if _journal_open:
					_close_journal()
				else:
					_open_journal()
			elif _map_open or _journal_open:
				pass  # overlays swallow riding inputs while open
			elif event.is_action_pressed("pause_game"):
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
	_restore_bike_camera()
	_show_panel(_title_panel, false)
	_show_panel(_pause_panel, false, false)
	_show_panel(_summary_panel, false)
	bike.set("controls_enabled", true)
	day_cycle.set("paused", false)
	_round_started_at = _elapsed
	_trust_at_day_start = delivery_manager.trust
	audio.set_music_theme(season_manager.season_name().to_lower())
	audio.start_music()
	audio.play("click")
	_toast("Day %d — %s. Pick up today's parcels at the post office." % [
		day_cycle.day, season_manager.season_name()])
	_refresh_markers()


func new_game() -> void:
	stamps = []
	delivery_manager.reset_game()
	dialogue.reset()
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
	if DemoModeScript.demo_finished(day_cycle.day, _demo_enabled()):
		_show_demo_end()
		return
	day_cycle.day += 1
	day_cycle.time_of_day = 8.0
	# The season turns every three days, so routes keep changing.
	if day_cycle.day > 1 and (day_cycle.day - 1) % 3 == 0:
		season_manager.set_season((season_manager.current_season + 1) % 4)
	delivery_manager.start_day(day_cycle.day)
	_place_bike_at_spawn()
	state = GameState.PLAYING
	_show_panel(_summary_panel, false)
	bike.set("controls_enabled", true)
	day_cycle.set("paused", false)
	_round_started_at = _elapsed
	_trust_at_day_start = delivery_manager.trust
	save_game()
	audio.play("complete")
	_toast("Day %d — %s. New parcels are waiting at the post office." % [
		day_cycle.day, season_manager.season_name()])
	_apply_season()
	_refresh_markers()
	_update_rich_presence("playing")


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
		_show_panel(_pause_panel, true)
		bike.set("controls_enabled", false)
		day_cycle.set("paused", true)
		_sync_audio_controls()
		audio.play("ui_open")
	elif not paused and state == GameState.PAUSED:
		state = GameState.PLAYING
		_show_panel(_pause_panel, false)
		bike.set("controls_enabled", not _dialogue_open)
		day_cycle.set("paused", false)
		audio.play("ui_back")


func _show_summary() -> void:
	state = GameState.SUMMARY
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	var minutes := int((_elapsed - _round_started_at) / 60.0)
	var seconds := int(_elapsed - _round_started_at) % 60
	var stamps := ""
	for i in delivery_manager.delivered_count():
		stamps += "★ "
	_summary_stamps.text = stamps.strip_edges()
	var tomorrow_season: int = (season_manager.current_season + 1) % 4 \
		if day_cycle.day % 3 == 0 else season_manager.current_season
	_summary_label.text = "Day %d complete!\n\nParcels delivered: %d/%d\nTrust gained today: +%d  (village trust %d)\nRound time: %d:%02d  •  Finished at %s\nTotal deliveries: %d\n\nTomorrow (%s): %s" % [
		day_cycle.day, delivery_manager.delivered_count(),
		delivery_manager.PARCELS_PER_DAY,
		delivery_manager.trust - _trust_at_day_start, delivery_manager.trust,
		minutes, seconds, day_cycle.time_string(),
		delivery_manager.total_delivered_ever,
		season_manager.season_name(tomorrow_season),
		", ".join(delivery_manager.targets_for_day(day_cycle.day + 1).map(
			func(id: String) -> String: return delivery_manager.home_name(id)))]
	if not _autotest:
		_summary_stamps.scale = Vector2(0.6, 0.6)
		_summary_stamps.pivot_offset = _summary_stamps.size * 0.5
		create_tween().tween_property(_summary_stamps, "scale", Vector2.ONE, 0.45) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show_panel(_summary_panel, true)
	_update_rich_presence("summary")
	audio.play("complete")
	save_game()


func _respawn() -> void:
	_place_bike_at_spawn()
	_toast("Back at the post office.")
	audio.play("click")


# --- objectives & interaction --------------------------------------------------

func objective() -> Dictionary:
	# {text, position} — the one thing the compass points at.
	if delivery_manager.is_round_complete():
		return {"text": "Round done! Return to the post office",
			"position": village["pickup_point"]}
	if delivery_manager.can_pick_up():
		return {"text": "Pick up %d parcels at the post office" % delivery_manager.PARCELS_PER_DAY,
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
		return {"text": "Deliver to %s (%s) — %d left" % [
			delivery_manager.home_name(best_id), delivery_manager.resident_name(best_id),
			delivery_manager.remaining_targets().size()],
			"position": village["delivery_points"][best_id]}
	return {"text": "Explore the village", "position": village["pickup_point"]}


func _nearest_interactable() -> Dictionary:
	var pos: Vector3 = bike.global_position
	var pickup: Vector3 = village["pickup_point"]
	if pos.distance_to(pickup) < INTERACT_RANGE:
		if delivery_manager.can_pick_up():
			return {"kind": "pickup", "prompt": "E — Pick up today's parcels"}
		if delivery_manager.is_round_complete():
			return {"kind": "return", "prompt": "E — Finish the round"}
	for home_id in village["delivery_points"].keys():
		var point: Vector3 = village["delivery_points"][home_id]
		if delivery_manager.can_deliver(home_id) and pos.distance_to(point) < INTERACT_RANGE:
			return {"kind": "deliver", "id": home_id,
				"prompt": "E — Deliver parcel to %s" % delivery_manager.home_name(home_id)}
	for person_id in village["npcs"].keys():
		var npc: Dictionary = village["npcs"][person_id]
		if pos.distance_to(npc["position"]) < INTERACT_RANGE:
			return {"kind": "npc", "id": person_id,
				"prompt": "E — Chat with %s" % npc["name"]}
	return {}


func _interact() -> void:
	if _dialogue_open:
		if _dialogue_text.visible_characters >= 0 and _dialogue_text.visible_characters < _dialogue_full_text.length():
			_dialogue_chars = _dialogue_full_text.length()
			_dialogue_text.visible_characters = -1
			audio.stop_voice()
			return
		_close_dialogue()
		return
	var target := _nearest_interactable()
	if target.is_empty():
		return
	match target["kind"]:
		"pickup":
			if delivery_manager.pick_up_parcels():
				audio.play("pickup")
				_toast("Parcels collected! Follow the compass to each cottage.")
		"return":
			_show_summary()
		"deliver":
			var home_id: String = target["id"]
			if delivery_manager.deliver(home_id):
				audio.play("delivery_jingle")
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
	_refresh_markers()


func _open_dialogue(person_id: String) -> void:
	_dialogue_open = true
	_dialogue_name.text = dialogue.person_name(person_id)
	_dialogue_portrait.text = _dialogue_name.text.left(1)
	_dialogue_portrait.add_theme_stylebox_override("normal",
		_style(DIALOGUE_COLOURS.get(person_id, Color(0.5, 0.45, 0.4)), 36))
	_dialogue_full_text = dialogue.next_line(person_id, delivery_manager.garden_shortcut_open)
	_dialogue_text.text = _dialogue_full_text
	_dialogue_chars = 0.0
	_dialogue_text.visible_characters = 0
	audio.play_voice(person_id, _dialogue_full_text)
	_show_panel(_dialogue_panel, true)
	bike.set("controls_enabled", false)
	audio.play("ui_page")


func _close_dialogue() -> void:
	_dialogue_open = false
	audio.stop_voice()
	_show_panel(_dialogue_panel, false)
	if state == GameState.PLAYING:
		bike.set("controls_enabled", true)


func _on_parcels_picked_up(_count: int) -> void:
	_refresh_markers()


func _on_parcel_delivered(home_id: String, _delivered: int, _total: int) -> void:
	# One stamp per delivery for the journal album (#66).
	_subtitle("[parcel delivered to %s]" % delivery_manager.home_name(home_id))
	achievements.record_delivery(season_manager.current_season, day_cycle.time_of_day, delivery_manager.trust)
	_update_rich_presence("playing")
	stamps.append({"home": delivery_manager.home_name(home_id),
		"day": day_cycle.day, "season": season_manager.season_name()})
	_refresh_markers()


func _on_all_delivered() -> void:
	achievements.record_round_complete(day_cycle.day)
	_refresh_markers()


func _on_trust_unlocked() -> void:
	audio.play("gate")
	achievements.unlock("GATE_OPEN")


func _on_season_changed(_new_season: int) -> void:
	_apply_season()
	_update_rich_presence("playing" if state == GameState.PLAYING else "title")
	if state == GameState.PLAYING:
		audio.set_music_theme(season_manager.season_name().to_lower())


func _on_bell() -> void:
	audio.play("bell")
	_subtitle("[bell rings]")
	achievements.record_bell()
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
	bike.call("set_parcels", delivery_manager.parcels_in_satchel)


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
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0 and _subtitle_label:
			_subtitle_label.visible = false
	if _path_playing and _photo_mode and _photo_mode.active:
		_path_time += delta
		_photo_mode.set_camera_pose(_camera_path.sample(_path_time))
		if _path_time >= _camera_path.duration():
			_path_playing = false
	if _auto_pedal and state == GameState.PLAYING:
		Input.action_press("pedal_forward")
	if state == GameState.TITLE and _title_camera:
		_update_title_camera(delta)
	_update_sky_and_lamps(delta)
	if _dialogue_open and _dialogue_text.visible_characters >= 0 \
			and _dialogue_text.visible_characters < _dialogue_full_text.length():
		_dialogue_chars += delta * 45.0
		_dialogue_text.visible_characters = mini(
			int(_dialogue_chars), _dialogue_full_text.length())
	audio.set_daypart(day_cycle.time_of_day)
	audio.update_ambience(season_manager.current_season, day_cycle.time_of_day, bike.global_position)
	if state == GameState.PLAYING:
		audio.update_bike_audio(bike.speed,
			Input.is_action_pressed("pedal_forward"),
			Input.is_action_pressed("brake"),
			surface_at(bike.global_position), delta)
	_update_bike_speed_multiplier()
	_animate_world(delta)
	_update_hud()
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
	if _autotest:
		_autotest_tick()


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
	# Villagers breathe, look at you, wave, and two take short strolls.
	for person_id in village["npcs"].keys():
		var npc: Dictionary = village["npcs"][person_id]
		var node := npc["node"] as Node3D
		var phase := float(npc.get("phase", 0.0))
		var home: Vector3 = npc.get("home", npc["position"])
		var patrol := Vector3.ZERO
		var walking := 0.0
		if person_id == "tom":
			var t := sin(_elapsed * 0.16 + phase)
			patrol = Vector3(t * 2.4, 0, sin(_elapsed * 0.08 + phase) * 0.5)
			walking = absf(cos(_elapsed * 0.16 + phase))
		elif person_id == "priya":
			var t2 := sin(_elapsed * 0.2 + phase)
			patrol = Vector3(t2 * 1.8, 0, cos(_elapsed * 0.1 + phase) * 0.35)
			walking = absf(cos(_elapsed * 0.2 + phase))
		var desired_pos := home + patrol
		var move_blend := 1.0 - exp(-2.4 * delta)
		node.position.x = lerpf(node.position.x, desired_pos.x, move_blend)
		node.position.z = lerpf(node.position.z, desired_pos.z, move_blend)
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


func _update_bike_speed_multiplier() -> void:
	var hill_centre: Vector3 = village["hill_centre"]
	var radius: float = village["hill_radius"]
	if bike.global_position.distance_to(hill_centre) < radius:
		bike.set("speed_multiplier", season_manager.route_speed_multiplier("hill_path"))
	else:
		bike.set("speed_multiplier", 1.0)


func surface_at(pos: Vector3) -> String:
	# Heuristic over the known path layout until surface types (MUD-164) land.
	var season: int = season_manager.current_season
	var hill_centre: Vector3 = village["hill_centre"]
	if season == SeasonManagerScript.Season.WINTER:
		return "ice" if pos.distance_to(hill_centre) < village["hill_radius"] else "snow"
	if absf(pos.x + 32.0) < 4.5 and absf(pos.z - 18.0) > 2.5:
		return "mud" if season == SeasonManagerScript.Season.SPRING else "gravel"
	var on_path := (absf(pos.x) < 1.9 and pos.z > -20.0 and pos.z < 28.0) \
		or (absf(pos.z - 10.0) < 1.9 and pos.x > -30.0 and pos.x < 36.0) \
		or (absf(pos.x + 26.0) < 1.9 and pos.z > -9.0 and pos.z < 21.0) \
		or (absf(pos.x - 36.0) < 1.9 and pos.z > -36.0 and pos.z < 20.0) \
		or (absf(pos.z - 18.0) < 1.8 and pos.x > -40.0 and pos.x < -24.0)
	return "road" if on_path else "grass"


func _setup_positional_audio() -> void:
	# World sounds live where they belong (#53).
	for river_pos in [Vector3(-32, 0.6, -24), Vector3(-32, 0.6, 4),
			Vector3(-32, 0.6, 26)]:
		_positional_audio.append(audio.make_positional(self, river_pos,
			"amb_river", "Ambience", 42.0, -11.0))
	for entry in village["sheep"]:
		_positional_audio.append(audio.make_positional(entry["node"],
			Vector3(0, 0.8, 0), "baa", "SFX", 26.0, -13.0))
	for home_id in village["delivery_points"]:
		var door: Vector3 = village["delivery_points"][home_id]
		_positional_audio.append(audio.make_positional(self,
			door + Vector3(0, 3.4, 0), "chimney", "SFX", 20.0, -17.0))
	_positional_audio.append(audio.make_positional(self,
		village["pickup_point"] + Vector3(0, 3.6, 0), "chimney", "SFX", 20.0, -17.0))
	for person_id in village["npcs"]:
		_positional_audio.append(audio.make_positional(
			village["npcs"][person_id]["node"], Vector3(0, 1.5, 0),
			"hum", "Voice", 13.0, -16.0))


func _setup_title_camera() -> void:
	_title_camera = Camera3D.new()
	_title_camera.name = "TitleCamera"
	_title_camera.fov = 55.0
	add_child(_title_camera)
	_update_title_camera(0.0)
	_title_camera.current = true


func _update_title_camera(delta: float) -> void:
	_title_angle += delta * 0.045
	var radius := 36.0
	_title_camera.global_position = Vector3(sin(_title_angle) * radius,
		13.0 + sin(_title_angle * 0.7) * 2.5, cos(_title_angle) * radius)
	_title_camera.look_at(Vector3(0, 2.0, 0), Vector3.UP)


func _restore_bike_camera() -> void:
	if _title_camera:
		_title_camera.current = false
	var bike_camera := bike.find_child("Camera3D", true, false) as Camera3D
	if bike_camera:
		bike_camera.current = true


func apply_quality(preset_name: String) -> void:
	if not QualityPresetsScript.PRESETS.has(preset_name):
		preset_name = "Medium"
	current_quality = preset_name
	var preset: Dictionary = QualityPresetsScript.PRESETS[preset_name]
	RenderingServer.directional_shadow_atlas_set_size(
		int(preset["shadow_atlas"]), true)
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X,
		Viewport.MSAA_4X, Viewport.MSAA_8X][clampi(
			[0, 2, 4, 8].find(int(preset["msaa"])), 0, 3)]
	if sun:
		sun.shadow_blur = float(preset["shadow_blur"])
	if environment:
		environment.glow_enabled = bool(preset["glow"])
	if village.has("seasonal_particles"):
		for key in village["seasonal_particles"]:
			var node: Node = village["seasonal_particles"][key]
			if node is GPUParticles3D:
				(node as GPUParticles3D).amount_ratio = float(preset["particle_ratio"])
	if village.has("grass") and season_manager.current_season != SeasonManagerScript.Season.WINTER:
		(village["grass"] as Node3D).visible = bool(preset["grass"])


func set_hud_hidden(hidden: bool) -> void:
	_hud_hidden = hidden
	settings["hud_hidden"] = hidden
	_save_settings()
	_update_hud()


func _show_loading_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_loading_overlay = ColorRect.new()
	_loading_overlay.theme = UiTheme
	_loading_overlay.color = Color(0.557, 0.788, 0.91, 1)
	_loading_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_loading_overlay)
	_loading_label = _make_label(_loading_overlay,
		"Postmark Valley\n\nDelivering the village…", 34, Color(0.36, 0.14, 0.09))
	_loading_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _finish_loading() -> void:
	if _loading_overlay == null:
		return
	var build_ms := Time.get_ticks_msec() - _build_started_msec
	_loading_label.text = "Postmark Valley\n\nReady!" if build_ms <= 500 \
		else "Postmark Valley\n\nVillage delivered."
	var overlay := _loading_overlay
	_loading_overlay = null
	if _autotest:
		overlay.visible = false
		return
	var tween := create_tween()
	tween.tween_interval(0.35)
	tween.tween_property(overlay, "modulate:a", 0.0, 0.45)
	tween.tween_callback(overlay.queue_free)


# --- HUD & menus -------------------------------------------------------------------

func _style(bg: Color, radius: int = 12) -> StyleBoxFlat:
	# Variant of the theme panel (assets/ui/theme.tres) in another colour.
	var s := UiTheme.get_stylebox("panel", "PanelContainer").duplicate() as StyleBoxFlat
	s.bg_color = bg
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	return s


func _make_label(parent: Node, text: String, size: int,
		colour: Color = Color(1, 0.98, 0.94)) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	parent.add_child(label)
	return label


func _make_button(parent: Control, text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 48)
	# Colours/styles come from assets/ui/theme.tres.
	button.mouse_entered.connect(func() -> void: audio.play("ui_hover"))
	button.focus_entered.connect(func() -> void: audio.play("ui_hover"))
	button.pressed.connect(func() -> void:
		audio.play("ui_select")
		callable.call())
	parent.add_child(button)
	return button


func _centre_card(title: String) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.theme = UiTheme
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
	status_panel.theme = UiTheme
	_status_panel = status_panel
	status_panel.position = Vector2(14, 12)
	status_panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.16, 0.24, 0.72)))
	_hud.add_child(status_panel)
	_status_label = _make_label(status_panel, "", 17)
	# Objective + compass (top-centre).
	var objective_panel := PanelContainer.new()
	objective_panel.theme = UiTheme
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
	# Clock/season chip (top-right).
	_clock_panel = PanelContainer.new()
	_clock_panel.theme = UiTheme
	_clock_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_clock_panel.offset_left = -196
	_clock_panel.offset_right = -14
	_clock_panel.offset_top = 12
	_clock_panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.16, 0.24, 0.72)))
	_hud.add_child(_clock_panel)
	_clock_label = _make_label(_clock_panel, "", 18)
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Toast + prompt + controls hint.
	_toast_label = _make_label(_hud, "", 23, Color(1.0, 0.95, 0.8))
	_toast_label.theme = UiTheme
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -420
	_toast_label.offset_right = 420
	_toast_label.offset_top = 96  # below the objective bar at every aspect (#72)
	_toast_label.custom_minimum_size = Vector2(840, 0)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label = _make_label(_hud, "", 24, Color(1.0, 0.9, 0.55))
	_prompt_label.theme = UiTheme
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
	hint.theme = UiTheme
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 14
	hint.offset_top = -34
	hint.text += "  •  H hide HUD"
	# Dialogue box.
	var dialogue_dim := PanelContainer.new()
	dialogue_dim.theme = UiTheme
	dialogue_dim.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue_dim.offset_left = -380
	dialogue_dim.offset_right = 380
	dialogue_dim.offset_top = -215
	dialogue_dim.offset_bottom = -55
	dialogue_dim.custom_minimum_size = Vector2(760, 0)
	dialogue_dim.add_theme_stylebox_override("panel", _style(Color(0.98, 0.95, 0.88, 0.97), 16))
	_hud.add_child(dialogue_dim)
	var dialogue_row := HBoxContainer.new()
	dialogue_row.add_theme_constant_override("separation", 16)
	dialogue_dim.add_child(dialogue_row)
	_dialogue_portrait = _make_label(dialogue_row, "?", 34, Color(1, 0.98, 0.94))
	_dialogue_portrait.custom_minimum_size = Vector2(72, 72)
	_dialogue_portrait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialogue_portrait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var dialogue_box := VBoxContainer.new()
	dialogue_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue_row.add_child(dialogue_box)
	_dialogue_name = _make_label(dialogue_box, "", 22, Color(0.45, 0.16, 0.14))
	_dialogue_text = _make_label(dialogue_box, "", 24, Color(0.2, 0.17, 0.14))
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var dialogue_hint := _make_label(dialogue_box, "E — skip / close", 15, Color(0.45, 0.4, 0.35))
	dialogue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dialogue_panel = dialogue_dim
	_dialogue_panel.visible = false
	_build_title()
	_build_settings()
	_build_credits()
	_build_confirm()
	_build_pause()
	_build_summary()
	_build_map()
	_build_journal()
	_build_demo_end()


func _build_title() -> void:
	var box := _centre_card("Postmark Valley")
	_title_panel = box.get_parent().get_parent().get_parent()
	(_title_panel as ColorRect).color = Color(0.08, 0.1, 0.16, 0.16)
	var sub := _make_label(box, "A cosy village postman game.\nRide the round, deliver the parcels,\nwatch the seasons change the routes.",
		20, Color(0.32, 0.27, 0.22))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_buttons["continue"] = _make_button(box, "Continue", func() -> void: continue_game())
	_menu_buttons["new"] = _make_button(box, "New game", func() -> void:
		if FileAccess.file_exists(SAVE_PATH):
			_show_confirm("Start a new game? Your saved round will be overwritten.",
				func() -> void: new_game())
		else:
			new_game())
	_menu_buttons["load"] = _make_button(box, "Load game", func() -> void: continue_game())
	_menu_buttons["settings"] = _make_button(box, "Settings",
		func() -> void: _open_settings(_title_panel))
	_menu_buttons["credits"] = _make_button(box, "Credits", func() -> void:
		_show_panel(_title_panel, false, false)
		_show_panel(_credits_panel, true))
	_menu_buttons["quit"] = _make_button(box, "Quit", func() -> void:
		_show_confirm("Quit Postmark Valley?", func() -> void: get_tree().quit()))
	_continue_button = _menu_buttons["continue"]
	_refresh_menu_buttons()
	var controls := _make_label(box,
		"W/S or arrow keys ride  •  A/D steer  •  Space brake\nE interact  •  B bell  •  R back to post office  •  Esc pause  •  M mute",
		16, Color(0.45, 0.4, 0.35))
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_panel.visible = true


func _refresh_menu_buttons() -> void:
	var has_save := FileAccess.file_exists(SAVE_PATH)
	if _menu_buttons.has("continue"):
		(_menu_buttons["continue"] as Button).disabled = not has_save
		(_menu_buttons["load"] as Button).disabled = not has_save


func _show_confirm(text: String, action: Callable) -> void:
	_confirm_label.text = text
	_confirm_action = action
	_show_panel(_confirm_panel, true)


func _build_confirm() -> void:
	var box := _centre_card("Are you sure?")
	_confirm_panel = box.get_parent().get_parent().get_parent()
	_confirm_label = _make_label(box, "", 19, Color(0.32, 0.27, 0.22))
	_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_make_button(box, "Yes", func() -> void:
		_show_panel(_confirm_panel, false, false)
		if _confirm_action.is_valid():
			_confirm_action.call())
	_make_button(box, "No, go back", func() -> void:
		audio.play("ui_back")
		_show_panel(_confirm_panel, false))


func _build_credits() -> void:
	var box := _centre_card("Credits")
	_credits_panel = box.get_parent().get_parent().get_parent()
	var text := _make_label(box,
		"Postmark Valley\n\nA cosy village postman game by Humza.\nVillage, bike, seasons and every sound\nbuilt in code — original synthesised audio,\nno downloaded assets.\n\nFont: Noto Sans (SIL Open Font License).\nEngine: Godot 4.7.2.",
		19, Color(0.32, 0.27, 0.22))
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_button(box, "Back", func() -> void:
		audio.play("ui_back")
		_show_panel(_credits_panel, false, false)
		_show_panel(_title_panel, true))


func _build_settings() -> void:
	var box := _centre_card("Settings")
	_settings_panel = box.get_parent().get_parent().get_parent()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_settings_box = VBoxContainer.new()
	_settings_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_settings_box)
	_build_graphics_rows(_settings_box)
	_build_audio_rows(_settings_box)
	_build_camera_rows(_settings_box)
	_build_controls_rows(_settings_box)
	_build_accessibility_rows(_settings_box)
	_build_display_rows(_settings_box)
	_build_support_rows(_settings_box)
	_build_privacy_rows(_settings_box)
	_make_button(box, "Back", func() -> void: _close_settings())


func _load_settings() -> void:
	settings = {}
	if FileAccess.file_exists(SETTINGS_PATH):
		var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
		if file:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				settings = parsed


func _save_settings() -> void:
	# Merge so audio keys written by AudioManager survive.
	var data: Dictionary = {}
	if FileAccess.file_exists(SETTINGS_PATH):
		var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
		if file:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				data = parsed
	for key in settings:
		data[key] = settings[key]
	var out := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if out:
		out.store_string(JSON.stringify(data))
		out.close()


func _settings_row(box: VBoxContainer, label_text: String, options: Array,
		selected: int, on_pick: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := _make_label(row, label_text, 18, Color(0.32, 0.27, 0.22))
	label.custom_minimum_size = Vector2(170, 0)
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(190, 40)
	for option in options:
		picker.add_item(str(option))
	picker.selected = clampi(selected, 0, options.size() - 1)
	picker.item_selected.connect(func(index: int) -> void:
		audio.play("ui_select")
		on_pick.call(index))
	row.add_child(picker)
	return picker


func _graphics() -> Dictionary:
	return settings.get("graphics", {})


func _set_graphics(key: String, value: Variant) -> void:
	var graphics := _graphics().duplicate()
	graphics[key] = value
	settings["graphics"] = graphics
	_save_settings()
	_apply_graphics_settings()


func _build_graphics_rows(box: VBoxContainer) -> void:
	var heading := _make_label(box, "Graphics", 22, Color(0.45, 0.16, 0.14))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var resolutions := ["1280x720", "1600x900", "1920x1080", "2560x1440"]
	_graphics_controls["resolution"] = _settings_row(box, "Resolution",
		resolutions, resolutions.find(str(_graphics().get("resolution", "1280x720"))),
		func(i: int) -> void: _set_graphics("resolution", resolutions[i]))
	var modes := ["Windowed", "Fullscreen", "Borderless"]
	_graphics_controls["window_mode"] = _settings_row(box, "Window",
		modes, modes.find(str(_graphics().get("window_mode", "Windowed"))),
		func(i: int) -> void: _set_graphics("window_mode", modes[i]))
	var vsync_options := ["On", "Off", "Adaptive"]
	_graphics_controls["vsync"] = _settings_row(box, "VSync",
		vsync_options, vsync_options.find(str(_graphics().get("vsync", "On"))),
		func(i: int) -> void: _set_graphics("vsync", vsync_options[i]))
	var fps_options := ["Unlimited", "30", "60", "120"]
	_graphics_controls["fps_cap"] = _settings_row(box, "FPS cap",
		fps_options, fps_options.find(str(int(_graphics().get("fps_cap", 0)))) \
			if int(_graphics().get("fps_cap", 0)) > 0 else 0,
		func(i: int) -> void: _set_graphics("fps_cap",
			0 if i == 0 else int(fps_options[i])))
	_graphics_controls["quality"] = _settings_row(box, "Quality",
		QualityPresetsScript.NAMES,
		QualityPresetsScript.NAMES.find(str(_graphics().get("quality", "Medium"))),
		func(i: int) -> void: _set_graphics("quality", QualityPresetsScript.NAMES[i]))


func _apply_graphics_settings() -> void:
	var graphics := _graphics()
	Engine.max_fps = int(graphics.get("fps_cap", 0))
	apply_quality(str(graphics.get("quality", "Medium")))
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	match str(graphics.get("vsync", "On")):
		"On": DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		"Off": DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		"Adaptive": DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ADAPTIVE)
	match str(graphics.get("window_mode", "Windowed")):
		"Fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"Borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var parts := str(graphics.get("resolution", "1280x720")).split("x")
			if parts.size() == 2:
				DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))


func _build_audio_rows(box: VBoxContainer) -> void:
	var heading := _make_label(box, "Audio", 22, Color(0.45, 0.16, 0.14))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for bus_name in audio.BUS_NAMES:
		var row := HBoxContainer.new()
		box.add_child(row)
		var label := _make_label(row, bus_name, 18, Color(0.32, 0.27, 0.22))
		label.custom_minimum_size = Vector2(110, 0)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(230, 36)
		slider.set_value_no_signal(audio.get_bus_volume(bus_name))
		slider.value_changed.connect(func(value: float) -> void:
			audio.set_bus_volume(bus_name, value))
		row.add_child(slider)
		_bus_sliders[bus_name] = slider
	var mute_row := HBoxContainer.new()
	box.add_child(mute_row)
	_mute_check = CheckBox.new()
	_mute_check.text = "Mute all"
	_mute_check.set_pressed_no_signal(audio.muted)
	_mute_check.toggled.connect(func(on: bool) -> void: audio.set_muted(on))
	mute_row.add_child(_mute_check)
	_make_button(box, "Test sound", func() -> void: audio.play("delivery_jingle"))


func _sync_bus_sliders() -> void:
	for bus_name in _bus_sliders:
		(_bus_sliders[bus_name] as HSlider).set_value_no_signal(
			audio.get_bus_volume(bus_name))
	if _mute_check:
		_mute_check.set_pressed_no_signal(audio.muted)


func _camera() -> Dictionary:
	return settings.get("camera", {})


func _set_camera(key: String, value: Variant) -> void:
	var camera := _camera().duplicate()
	camera[key] = value
	settings["camera"] = camera
	_save_settings()
	_apply_camera_settings()


func _apply_camera_settings() -> void:
	if bike == null:
		return
	bike.set("camera_sensitivity", clampf(float(_camera().get("sensitivity", 1.0)), 0.4, 2.0))
	bike.set("camera_invert_look", bool(_camera().get("invert", false)))
	bike.set("camera_distance_factor", clampf(float(_camera().get("distance", 1.0)), 0.7, 1.4))


func _camera_slider(box: VBoxContainer, label_text: String, key: String,
		min_value: float, max_value: float, default_value: float) -> HSlider:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := _make_label(row, label_text, 18, Color(0.32, 0.27, 0.22))
	label.custom_minimum_size = Vector2(170, 0)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(190, 36)
	slider.set_value_no_signal(float(_camera().get(key, default_value)))
	slider.value_changed.connect(func(value: float) -> void: _set_camera(key, value))
	row.add_child(slider)
	return slider


func _build_camera_rows(box: VBoxContainer) -> void:
	var heading := _make_label(box, "Camera", 22, Color(0.45, 0.16, 0.14))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_camera_slider(box, "Sensitivity", "sensitivity", 0.4, 2.0, 1.0)
	_camera_slider(box, "Distance", "distance", 0.7, 1.4, 1.0)
	var invert := CheckBox.new()
	invert.text = "Invert look-ahead"
	invert.set_pressed_no_signal(bool(_camera().get("invert", false)))
	invert.toggled.connect(func(on: bool) -> void: _set_camera("invert", on))
	box.add_child(invert)


func _open_settings(return_to: Control) -> void:
	_panel_return = return_to
	_sync_bus_sliders()
	_show_panel(return_to, false, false)
	_show_panel(_settings_panel, true)
	audio.play("ui_open")


func _close_settings() -> void:
	audio.play("ui_back")
	_show_panel(_settings_panel, false, false)
	if _panel_return:
		_show_panel(_panel_return, true)


var _debug_buttons: Array = []
var _loading_overlay: ColorRect
var _loading_label: Label
var _build_started_msec: int = 0


func _quit_to_title() -> void:
	_show_panel(_pause_panel, false, false)
	state = GameState.TITLE
	if _title_camera:
		_title_camera.current = true
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	_refresh_menu_buttons()
	_show_panel(_title_panel, true)


func _build_pause() -> void:
	var box := _centre_card("Paused")
	_pause_panel = box.get_parent().get_parent().get_parent()
	_make_button(box, "Resume", func() -> void: _set_paused(false))
	_make_button(box, "Settings", func() -> void: _open_settings(_pause_panel))
	_make_button(box, "Save game", func() -> void:
		if save_game():
			_toast("Game saved."))
	_make_button(box, "Load game", func() -> void:
		if load_game():
			_set_paused(false)
			_toast("Game loaded."))
	_make_button(box, "Restart today", func() -> void: restart_day())
	# Debug-only helpers: invisible in release exports.
	_debug_buttons.append(_make_button(box, "Change season (test)", func() -> void:
		season_manager.cycle_season()
		_toast("Season: %s" % season_manager.season_name())))
	_debug_buttons.append(_make_button(box, "Advance time 2 hours", func() -> void:
		day_cycle.advance_hours(2.0)
		_toast("Time: %s" % day_cycle.time_string())))
	for button in _debug_buttons:
		(button as Button).visible = OS.is_debug_build()
	_make_button(box, "Quit to title", func() -> void:
		_show_confirm("Quit to the title screen? Unsaved progress today will be lost.",
			func() -> void: _quit_to_title()))


func _build_summary() -> void:
	var box := _centre_card("Round Complete")
	_summary_panel = box.get_parent().get_parent().get_parent()
	_summary_stamps = _make_label(box, "", 36, Color(0.85, 0.62, 0.15))
	_summary_stamps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_label = _make_label(box, "", 21, Color(0.32, 0.27, 0.22))
	_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_button(box, "Start next day", func() -> void: start_next_day())


func _sync_audio_controls() -> void:
	_sync_bus_sliders()
	if _volume_slider:
		_volume_slider.set_value_no_signal(audio.volume)
	if _mute_check:
		_mute_check.set_pressed_no_signal(audio.muted)


func _toast(text: String) -> void:
	_toast_label.text = text
	_toast_label.modulate.a = 0.0
	_toast_timer = 4.5


func _update_hud() -> void:
	var hud_visible := state == GameState.PLAYING and not _hud_hidden
	_status_panel.visible = hud_visible
	_objective_panel.visible = hud_visible
	_hint_label.visible = hud_visible
	if _clock_panel:
		_clock_panel.visible = hud_visible
		_clock_label.text = "%s  •  %s\nDay %d" % [day_cycle.time_string(),
			season_manager.season_name(), day_cycle.day]
	var pips := ""
	for i in delivery_manager.PARCELS_PER_DAY:
		pips += "● " if i < delivery_manager.parcels_in_satchel else "○ "
	_status_label.text = "Satchel  %s\nDelivered: %d/%d  •  Trust: %d\n%s km/h" % [
		pips.strip_edges(), delivery_manager.delivered_count(),
		delivery_manager.PARCELS_PER_DAY, delivery_manager.trust,
		str(int(round(bike.call("speed_kmh"))))]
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

func save_game() -> bool:
	var state_data: Dictionary = {
		"version": 2,
		"day": day_cycle.day,
		"time_of_day": day_cycle.time_of_day,
		"season": season_manager.current_season,
		"delivery": delivery_manager.state_dict(),
		"bike_position": [bike.global_position.x, bike.global_position.y, bike.global_position.z],
		"bike_yaw": bike.rotation.y,
		"stamps": stamps,
	}
	# Timestamped, atomic, one backup deep: Steam Cloud-ready (#97).
	if not SaveCloudScript.write_atomic(SAVE_PATH,
			JSON.stringify(SaveCloudScript.stamp(state_data))):
		push_error("Could not open save file for writing.")
		return false
	return true


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		_toast("No save file yet.")
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		_toast("That save file looks broken — starting fresh is safest.")
		return false
	var data: Dictionary = parsed
	day_cycle.day = maxi(1, int(data.get("day", 1)))
	day_cycle.time_of_day = clampf(float(data.get("time_of_day", 8.0)), 0.0, 23.99)
	delivery_manager.load_state_dict(data.get("delivery", {}))
	stamps = data.get("stamps", []) if typeof(data.get("stamps", [])) == TYPE_ARRAY else []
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
			_autotest_check(analytics.self_test().is_empty(),
				"analytics opt-in: off by default, local queue, no send (#134)")
			_autotest_check(LogCaptureScript.self_test(
				SaveCloudScript.GAME_VERSION).is_empty(),
				"file logging + rotation + version banner (#130)")
			_autotest_check(CameraPathScript.self_test().is_empty(),
				"trailer camera path spline through keyframes (#117)")
			_autotest_check(DemoModeScript.self_test().is_empty()
				and _demo_panel != null,
				"demo mode: flag, day-2 end, wishlist placeholder (#107)")
			_autotest_check(_overlay_pause_logic_ok(),
				"overlay pause only resumes its own pause (#101)")
			_autotest_check(rich_presence.self_test().is_empty(),
				"rich presence strings + offline tracking (#99)")
			_autotest_check(SaveCloudScript.self_test().is_empty(),
				"cloud-ready saves: stamp, atomic write, backup, conflict rule (#97)")
			_autotest_check(achievements.self_test().is_empty(),
				"achievements: 18 defined, unlock + offline queue (#95)")
			_autotest_check(steam.self_test().is_empty(),
				"Steam wrapper no-ops safely without Steam (#93)")
			_autotest_check(SteamDeckScript.self_test().is_empty(),
				"Steam Deck detection + first-run defaults (#83)")
			_autotest_check(DisplayHandlingScript.self_test().is_empty(),
				"display handling: auto-pause rule + window clamp (#82)")
			_autotest_check(LodScript.self_test(get_node("Village")).is_empty(),
				"LOD visibility ranges applied to props, landmarks exempt (#78)")
			_autotest_check(PhotoModeScript.self_test().is_empty(),
				"photo mode filters defined (#74)")
			_autotest_check(UiScalingScript.self_test().is_empty(),
				"UI scaling: 16:9/16:10/ultrawide classification + panel fits (#72)")
			_autotest_check(AccessibilityScript.self_test().is_empty()
				and _subtitle_label != null,
				"accessibility options + subtitles present (#69)")
			_autotest_check(JournalScript.self_test().is_empty()
				and _journal_panel != null,
				"journal: quests/people/stamps pages build (#66)")
			_autotest_check(MapScreenScript.self_test().is_empty()
				and _map_panel != null,
				"map screen: transform, route words, panel built (#65)")
			_autotest_check(MenuFocusScript.self_test(_title_panel).is_empty(),
				"controller menu navigation: pad ui actions + focus chain (#63)")
			_autotest_check(InputBindingsScript.self_test().is_empty(),
				"control rebinding: rebind, save, restore, reset (#62)")
			_autotest_check(_title_camera != null and _title_camera.current,
				"title screen shows the living village (title camera active)")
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
			_autotest_check(UiTheme != null
				and UiTheme.get_stylebox("normal", "Button") != null
				and (_title_panel as Control).theme == UiTheme,
				"UI theme resource applied to title/HUD")
			_autotest_check(UiTheme.default_font != null
				and ResourceLoader.exists("res://assets/fonts/NotoSans-Bold.ttf"),
				"OFL font bundled and set as theme font")
			_autotest_check(audio.music_theme_names().size() == 5,
				"four season themes plus a title theme defined")
			var winter_stream: AudioStreamWAV = audio.music_stream("winter")
			_autotest_check(winter_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
				and winter_stream.data != audio.music_stream("spring").data,
				"season themes are seamless loops and distinct")
			audio.set_daypart(23.0)
			var night_cutoff: float = audio._music_filter.cutoff_hz
			audio.set_daypart(12.0)
			_autotest_check(night_cutoff < audio._music_filter.cutoff_hz,
				"night music variant is softer/filtered vs day")
			audio.set_music_theme("summer")
			_autotest_check(audio.current_music_theme == "summer",
				"music crossfade targets the new theme")
			audio.set_music_theme("spring")
			for surface in ["road", "grass", "gravel", "mud", "snow", "ice"]:
				_autotest_check(audio._streams.has("tyre_" + surface),
					"tyre sound exists: " + surface)
			_autotest_check(audio._streams.has("freewheel")
				and audio._streams.has("chain") and audio._streams.has("brake"),
				"freewheel, chain and brake sounds exist")
			_autotest_check(surface_at(Vector3(0, 0, 4)) == "road"
				and surface_at(Vector3(18, 0, -20)) == "grass",
				"surface heuristic: path is road, field is grass")
			audio.update_ambience(1, 12.0, Vector3(0, 0, 0))
			_autotest_check(audio.ambience_targets["birds"] > 0.8
				and audio.ambience_targets["insects"] < 0.1,
				"summer noon: birds up, insects down")
			audio.update_ambience(1, 23.0, Vector3(-32, 0, 18))
			_autotest_check(audio.ambience_targets["insects"] > 0.8
				and audio.ambience_targets["river"] > 0.9,
				"summer night at bridge: insects and river up")
			audio.update_ambience(3, 12.0, Vector3(30, 0, 0))
			_autotest_check(audio.ambience_targets["birds"] == 0.0
				and audio.ambience_targets["river"] < 0.2,
				"winter far from river: no birds, river quiet")
			for ui_sound in ["ui_hover", "ui_select", "ui_back", "ui_open",
					"ui_page", "delivery_jingle"]:
				_autotest_check(audio._streams.has(ui_sound)
					and audio.SOUND_BUS[ui_sound] == "UI",
					"UI sound on UI bus: " + ui_sound)
			_autotest_check(audio._streams["voice_mabel"].data
				!= audio._streams["voice_tom"].data,
				"residents have distinct synthetic babble voices")
			audio.play_voice("mabel", "Morning, dear! Parcels for the cottages today.")
			_autotest_check(not audio._voice_queue.is_empty()
				and audio._voice_players[0].bus == "Voice",
				"voice bark queues syllables on the Voice bus")
			audio.stop_voice()
			_autotest_check(_positional_audio.size() >= 12,
				"positional audio sources placed in the world (%d)" % _positional_audio.size())
			var first_3d: AudioStreamPlayer3D = _positional_audio[0]
			_autotest_check(first_3d.attenuation_model
				== AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
				and first_3d.max_distance > 10.0,
				"3D players use sensible distance falloff")
			_autotest_check(audio.loudest_stream_peak() <= 0.98,
				"no synthesised stream clips (peak %.2f)" % audio.loudest_stream_peak())
			var master_idx := AudioServer.get_bus_index("Master")
			var has_limiter := false
			for i in AudioServer.get_bus_effect_count(master_idx):
				if AudioServer.get_bus_effect(master_idx, i) is AudioEffectLimiter:
					has_limiter = true
			_autotest_check(has_limiter, "Master bus limiter prevents clipping")
			var angle_before := _title_angle
			_update_title_camera(1.0)
			_autotest_check(_title_angle > angle_before,
				"title camera pans slowly over the valley")
			_autotest_check(_menu_buttons.size() == 6,
				"main menu has Continue/New/Load/Settings/Credits/Quit")
			_show_confirm("Test?", func() -> void: pass)
			_autotest_check(_confirm_panel.visible, "quit/new-game confirm dialog shows")
			_show_panel(_confirm_panel, false, false)
			apply_quality("Low")
			_autotest_check(get_viewport().msaa_3d == Viewport.MSAA_DISABLED
				and current_quality == "Low", "Low preset disables MSAA")
			apply_quality("High")
			_autotest_check(get_viewport().msaa_3d == Viewport.MSAA_4X,
				"High preset uses 4x MSAA")
			apply_quality("Medium")
			_autotest_check(_graphics_controls.size() == 5,
				"graphics settings rows built (resolution/window/vsync/fps/quality)")
			_set_graphics("fps_cap", 60)
			_autotest_check(Engine.max_fps == 60
				and int(_graphics().get("fps_cap", 0)) == 60,
				"FPS cap applies and persists in settings")
			_set_graphics("fps_cap", 0)
			_autotest_check(_bus_sliders.size() == 6,
				"audio settings slider per bus")
			(_bus_sliders["SFX"] as HSlider).value = 0.4
			_autotest_check(absf(audio.get_bus_volume("SFX") - 0.4) < 0.01,
				"bus slider applies and saves")
			(_bus_sliders["SFX"] as HSlider).value = 0.9
			set_hud_hidden(true)
			_autotest_check(not _status_panel.visible and not _clock_panel.visible,
				"hide-HUD toggle hides status/clock/objective")
			set_hud_hidden(false)
			_update_hud()
			_autotest_check(_status_label.text.contains("Satchel")
				and _clock_label.text.contains("Day"),
				"HUD shows satchel pips and clock/season chip")
			_open_dialogue("mabel")
			_autotest_check(_dialogue_portrait.text == "M"
				and _dialogue_text.visible_characters == 0,
				"dialogue portrait medallion + typewriter starts")
			_interact()
			_autotest_check(_dialogue_text.visible_characters == -1,
				"E skips typewriter to full line")
			_interact()
			_autotest_check(not _dialogue_open, "E again closes dialogue")
			_set_camera("distance", 1.3)
			_autotest_check(absf(float(bike.get("camera_distance_factor")) - 1.3) < 0.01,
				"camera distance option applies to bike camera")
			_set_camera("distance", 1.0)
			_autotest_check(_debug_buttons.size() == 2
				and (_debug_buttons[0] as Button).visible == OS.is_debug_build(),
				"pause debug buttons only in debug builds")
			_autotest_check(str(ProjectSettings.get_setting(
					"application/boot_splash/image", "")) == "res://assets/splash.png"
				and ResourceLoader.exists("res://assets/splash.png"),
				"custom boot splash configured")
			_autotest_check(_loading_label != null
				and _loading_label.text.contains("Postmark Valley"),
				"loading overlay shown while village builds")
		1:
			_teleport_bike(village["pickup_point"])
			_interact()
			_autotest_check(delivery_manager.parcels_in_satchel == 3, "pickup via interact gives 3 parcels")
			_autotest_check(objective()["text"].contains("Deliver to"), "objective switches to delivery")
		2:
			_teleport_bike(village["delivery_points"][targets[0]])
			_interact()
			_autotest_check(delivery_manager.delivered_count() == 1, "first delivery via interact")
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
			_autotest_check(_summary_stamps.text.contains("★")
				and _summary_label.text.contains("Trust gained today")
				and _summary_label.text.contains("Tomorrow"),
				"summary v2: stamps, trust gained, tomorrow season/targets")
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
			_interact()  # skip typewriter
			_interact()  # close
			_autotest_check(not _dialogue_open and bike.controls_enabled, "chat closes and frees the bike")
			# Pause and resume.
			_set_paused(true)
			_autotest_check(state == GameState.PAUSED, "pause opens")
			_set_paused(false)
			_autotest_check(state == GameState.PLAYING, "pause resumes")
			# Respawn returns to the post office.
			_teleport_bike(Vector3(40, 0, 40))
			_respawn()
			_autotest_check(bike.global_position.distance_to(Vector3(0, 0, -8.5)) < 2.0,
				"respawn returns to the post office")
			# Horizontal only: spawn sets the bike 0.4 above ground, so Y settles.
			var interp := bike.get_global_transform_interpolated().origin
			_autotest_check(Vector2(interp.x, interp.z).distance_to(
				Vector2(bike.global_position.x, bike.global_position.z)) < 0.05,
				"teleport resets physics interpolation (no streak)")
		7:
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
			_autotest_check(delivery_manager.trust == 3, "load restores trust")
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
				Input.action_press("pedal_forward")
				Input.action_press("steer_right")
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
				if not _autotest_failed:
					print("AUTOTEST PASS — full game loop verified (%d checks, %.0f fps in this run)" % [
						_autotest_count, Engine.get_frames_per_second()])
					get_tree().quit(0)
				_feel_state = 11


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


# --- control rebinding (#62) ---------------------------------------------------

var _rebinding_action: String = ""
var _rebind_buttons: Dictionary = {}


func _build_controls_rows(box: VBoxContainer) -> void:
	var heading := _make_label(box, "Controls (click, then press a key or pad button)",
		22, Color(0.45, 0.16, 0.14))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for action in InputBindingsScript.ACTIONS:
		var row := HBoxContainer.new()
		box.add_child(row)
		var label := _make_label(row, InputBindingsScript.ACTIONS[action]["label"],
			17, Color(0.32, 0.27, 0.22))
		label.custom_minimum_size = Vector2(170, 0)
		var button := Button.new()
		button.custom_minimum_size = Vector2(230, 38)
		button.text = InputBindingsScript.binding_label(action)
		button.pressed.connect(func() -> void:
			_rebinding_action = action
			button.text = "Press a key / pad button… (Esc cancels)")
		row.add_child(button)
		_rebind_buttons[action] = button
	_make_button(box, "Reset controls to defaults", func() -> void:
		InputBindingsScript.apply_defaults()
		settings.erase("bindings")
		_save_settings()
		_refresh_rebind_buttons()
		_toast("Controls reset to defaults."))


func _refresh_rebind_buttons() -> void:
	for action in _rebind_buttons:
		(_rebind_buttons[action] as Button).text = \
			InputBindingsScript.binding_label(action)


func _capture_rebind(event: InputEvent) -> void:
	var action := _rebinding_action
	if event is InputEventKey and (event as InputEventKey).pressed \
			and not (event as InputEventKey).echo:
		_rebinding_action = ""
		if (event as InputEventKey).physical_keycode == KEY_ESCAPE:
			_refresh_rebind_buttons()
			return
		var conflict: String = InputBindingsScript.rebind(action, event)
		settings["bindings"] = InputBindingsScript.serialize()
		_save_settings()
		_refresh_rebind_buttons()
		if conflict != "":
			_toast("That input was taken from %s." % \
				InputBindingsScript.ACTIONS[conflict]["label"])
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		_rebinding_action = ""
		var conflict2: String = InputBindingsScript.rebind(action, event)
		settings["bindings"] = InputBindingsScript.serialize()
		_save_settings()
		_refresh_rebind_buttons()
		if conflict2 != "":
			_toast("That button was taken from %s." % \
				InputBindingsScript.ACTIONS[conflict2]["label"])


# --- map screen (#65) ----------------------------------------------------------

var _map_panel: Control
var _map_screen: Control
var _map_open: bool = false


func _build_map() -> void:
	var dim := ColorRect.new()
	dim.theme = UiTheme
	dim.color = Color(0.08, 0.1, 0.16, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(centre)
	_map_screen = MapScreenScript.new()
	_map_screen.custom_minimum_size = Vector2(880, 620)
	centre.add_child(_map_screen)
	_map_panel = dim
	_map_panel.visible = false


func _open_map() -> void:
	var homes: Array = []
	for home_id in delivery_manager.HOME_IDS:
		homes.append({"id": home_id, "name": delivery_manager.home_name(home_id),
			"position": village["delivery_points"][home_id],
			"target": delivery_manager.todays_targets.has(home_id),
			"delivered": bool(delivery_manager.delivered.get(home_id, false))})
	_map_screen.homes = homes
	_map_screen.pickup_point = village["pickup_point"]
	_map_screen.player_position = bike.global_position
	_map_screen.player_yaw = bike.rotation.y
	_map_screen.season_name = season_manager.season_name()
	var states: Dictionary = {}
	for route in season_manager.ROUTE_NAMES:
		states[route] = season_manager.get_route_state(route)
	_map_screen.route_states = states
	_map_screen.colourblind_safe = bool(settings.get("accessibility", {}).get(
		"colourblind_safe", false)) if typeof(settings.get("accessibility", {})) == TYPE_DICTIONARY else false
	_map_open = true
	_check_map_reader()
	_show_panel(_map_panel, true)
	_map_screen.queue_redraw()
	bike.set("controls_enabled", false)
	audio.play("ui_open")


func _close_map() -> void:
	_map_open = false
	_show_panel(_map_panel, false)
	if state == GameState.PLAYING and not _dialogue_open:
		bike.set("controls_enabled", true)
	audio.play("ui_back")


# --- journal (#66) -------------------------------------------------------------

var stamps: Array = []
var _journal_panel: Control
var _journal_label: Label
var _journal_open: bool = false
var _journal_tab: int = 0


func _build_journal() -> void:
	var box := _centre_card("Journal")
	_journal_panel = box.get_parent().get_parent().get_parent()
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(tabs)
	for i in JournalScript.TABS.size():
		var tab_button := Button.new()
		tab_button.text = JournalScript.TABS[i]
		tab_button.custom_minimum_size = Vector2(140, 44)
		var index := i
		tab_button.pressed.connect(func() -> void:
			_journal_tab = index
			audio.play("ui_page")
			_refresh_journal())
		tabs.add_child(tab_button)
	_journal_label = _make_label(box, "", 19, Color(0.32, 0.27, 0.22))
	_journal_label.custom_minimum_size = Vector2(560, 380)
	_make_button(box, "Close journal", func() -> void: _close_journal())


func _refresh_journal() -> void:
	match _journal_tab:
		0:
			_journal_label.text = JournalScript.quests_page(day_cycle.day,
				season_manager.season_name(), objective()["text"],
				delivery_manager.todays_targets, delivery_manager.delivered,
				delivery_manager.HOME_NAMES, delivery_manager.RESIDENTS,
				delivery_manager.picked_up_today)
		1:
			_journal_label.text = JournalScript.people_page(dialogue.PEOPLE,
				delivery_manager.RESIDENTS, delivery_manager.trust,
				delivery_manager.garden_shortcut_open)
		2:
			_journal_label.text = JournalScript.stamps_page(stamps,
				delivery_manager.total_delivered_ever)


func _open_journal() -> void:
	_journal_open = true
	_check_map_reader()
	_refresh_journal()
	_show_panel(_journal_panel, true)
	bike.set("controls_enabled", false)
	audio.play("ui_open")


func _close_journal() -> void:
	_journal_open = false
	_show_panel(_journal_panel, false)
	if state == GameState.PLAYING and not _dialogue_open:
		bike.set("controls_enabled", true)
	audio.play("ui_back")


# --- accessibility (#69) -------------------------------------------------------

var _subtitle_label: Label
var _subtitle_timer: float = 0.0
var _auto_pedal: bool = false


func _accessibility() -> Dictionary:
	return AccessibilityScript.merged(settings.get("accessibility", {}))


func _set_accessibility(key: String, value: Variant) -> void:
	var options := _accessibility()
	options[key] = value
	settings["accessibility"] = options
	_save_settings()
	_apply_accessibility()


func _apply_accessibility() -> void:
	var options := _accessibility()
	if bike:
		bike.set("reduce_motion", bool(options["reduce_motion"]))
	if DisplayServer.get_name() != "headless":
		get_window().content_scale_factor = float(options["text_scale"])
	if _compass_label:
		# Colour-blind-safe compass: blue instead of gold; the arrow shape
		# and objective words already carry the meaning.
		_compass_label.add_theme_color_override("font_color",
			Color(0.35, 0.65, 1.0) if bool(options["colourblind_safe"])
			else Color(1.0, 0.82, 0.35))


func _build_accessibility_rows(box: VBoxContainer) -> void:
	_subtitle("")  # create the caption label up front
	_subtitle_label.visible = false
	_subtitle_timer = 0.0
	var heading := _make_label(box, "Accessibility", 22, Color(0.45, 0.16, 0.14))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var options := _accessibility()
	_settings_row(box, "Text size", AccessibilityScript.TEXT_SCALE_NAMES,
		AccessibilityScript.TEXT_SCALES.find(float(options["text_scale"])),
		func(i: int) -> void: _set_accessibility("text_scale",
			AccessibilityScript.TEXT_SCALES[i]))
	for entry in [["colourblind_safe", "Colour-blind-safe markers"],
			["reduce_motion", "Reduce motion (no FOV kick/shake)"],
			["subtitles", "Subtitles for sounds"],
			["pedal_toggle", "Toggle pedalling (tap W)"]]:
		var key: String = entry[0]
		var check := CheckBox.new()
		check.text = entry[1]
		check.set_pressed_no_signal(bool(options[key]))
		check.toggled.connect(func(on: bool) -> void:
			_set_accessibility(key, on))
		box.add_child(check)


func _subtitle(text: String) -> void:
	if not bool(_accessibility().get("subtitles", true)):
		return
	if _subtitle_label == null:
		_subtitle_label = _make_label(_hud, "", 19, Color(1, 1, 1))
		_subtitle_label.theme = UiTheme
		_subtitle_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_subtitle_label.offset_left = -320
		_subtitle_label.offset_right = 320
		_subtitle_label.offset_top = -64
		_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.text = text
	_subtitle_label.visible = true
	_subtitle_timer = 2.5


# --- photo mode (#74) ----------------------------------------------------------

var _photo_mode: Node3D
var _photo_hint: Label
var _photo_layer: CanvasLayer


func _enter_photo_mode() -> void:
	if _camera_path == null:
		_camera_path = CameraPathScript.new()
	if _photo_mode == null:
		_photo_mode = PhotoModeScript.new()
		add_child(_photo_mode)
		_photo_layer = CanvasLayer.new()
		_photo_layer.layer = 5
		add_child(_photo_layer)
		_photo_hint = _make_label(_photo_layer,
			"Photo mode: WASD fly, Q/E down/up, drag to look, F filter, Enter save, F2/Esc exit (Steam F12 works too)",
			17, Color(1, 1, 1, 0.9))
		_photo_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_photo_hint.offset_left = -520
		_photo_hint.offset_right = 520
		_photo_hint.offset_top = -40
		_photo_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_photo_mode.enter(bike.global_position, bike.rotation.y, environment)
	_hud.visible = false
	_photo_layer.visible = true
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	audio.play("ui_open")


func _exit_photo_mode() -> void:
	_photo_mode.exit()
	_hud.visible = true
	_photo_layer.visible = false
	var bike_camera: Camera3D = bike.get("_camera")
	if bike_camera:
		bike_camera.current = true
	bike.call("snap_camera_behind")
	if state == GameState.PLAYING:
		bike.set("controls_enabled", true)
		day_cycle.set("paused", false)
	audio.play("ui_back")


# --- display handling (#82) ----------------------------------------------------

var _focus_muted: bool = false


func _display_options() -> Dictionary:
	return DisplayHandlingScript.merged(settings.get("display", {}))


func _build_display_rows(box: VBoxContainer) -> void:
	var heading := _make_label(box, "Window", 22, Color(0.45, 0.16, 0.14))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var options := _display_options()
	for entry in [["auto_pause_on_focus_loss", "Auto-pause when window loses focus"],
			["remember_window", "Remember window position and monitor"]]:
		var key: String = entry[0]
		var check := CheckBox.new()
		check.text = entry[1]
		check.set_pressed_no_signal(bool(options[key]))
		check.toggled.connect(func(on: bool) -> void:
			var updated := _display_options()
			updated[key] = on
			settings["display"] = updated
			_save_settings())
		box.add_child(check)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			if DisplayHandlingScript.should_auto_pause(
					state == GameState.PLAYING, _dialogue_open,
					bool(_display_options()["auto_pause_on_focus_loss"])):
				_set_paused(true)
			# No audio blast from a background window.
			if not audio.muted:
				AudioServer.set_bus_mute(0, true)
				_focus_muted = true
			_remember_window()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			if _focus_muted:
				AudioServer.set_bus_mute(0, false)
				_focus_muted = false
		NOTIFICATION_WM_CLOSE_REQUEST:
			_remember_window()
			save_game()
			get_tree().quit()


func _remember_window() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	if not bool(_display_options()["remember_window"]):
		return
	settings["window"] = {
		"screen": DisplayServer.window_get_current_screen(),
		"position": [DisplayServer.window_get_position().x,
			DisplayServer.window_get_position().y],
		"size": [DisplayServer.window_get_size().x,
			DisplayServer.window_get_size().y],
	}
	_save_settings()


func _restore_window() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	if not bool(_display_options()["remember_window"]):
		return
	var saved: Variant = settings.get("window", {})
	if typeof(saved) != TYPE_DICTIONARY or saved.is_empty():
		return
	var screen := clampi(int(saved.get("screen", 0)), 0,
		maxi(0, DisplayServer.get_screen_count() - 1))
	var pos: Array = saved.get("position", [0, 0])
	var size: Array = saved.get("size", [1280, 720])
	if pos.size() != 2 or size.size() != 2:
		return
	var window_size := Vector2i(clampi(int(size[0]), 640, 7680),
		clampi(int(size[1]), 400, 4320))
	var clamped := DisplayHandlingScript.clamp_position(
		Vector2i(int(pos[0]), int(pos[1])), window_size,
		DisplayServer.screen_get_usable_rect(screen))
	DisplayServer.window_set_current_screen(screen)
	DisplayServer.window_set_size(window_size)
	DisplayServer.window_set_position(clamped)


var _opened_map_or_journal: Dictionary = {}


func _check_map_reader() -> void:
	_opened_map_or_journal["map" if _map_open else "journal"] = true
	if _opened_map_or_journal.size() >= 2:
		achievements.unlock("MAP_READER")


func _update_rich_presence(state_name: String) -> void:
	if rich_presence:
		rich_presence.update(state_name, season_manager.season_name(),
			day_cycle.day, delivery_manager.delivered_count(),
			delivery_manager.PARCELS_PER_DAY)


# --- Steam overlay pause (#101) ------------------------------------------------
# Shift+Tab pauses; closing the overlay resumes only if the overlay was
# what paused us (a manual pause stays paused). Without Steam this never
# fires, and focus-loss auto-pause (#82) covers alt-tab instead.

var _paused_by_overlay: bool = false


func _on_overlay_toggled(open: bool) -> void:
	if open:
		if state == GameState.PLAYING and not _dialogue_open:
			_paused_by_overlay = true
			_set_paused(true)
			_update_rich_presence("paused")
	elif _paused_by_overlay:
		_paused_by_overlay = false
		if state == GameState.PAUSED:
			_set_paused(false)
			_update_rich_presence("playing")


func _overlay_pause_logic_ok() -> bool:
	# Exercise the flag logic without a real overlay: simulate open/close
	# from the title state, which must not pause or resume anything.
	var was_state := state
	_on_overlay_toggled(true)
	var ok := state == was_state and not _paused_by_overlay
	_on_overlay_toggled(false)
	return ok and state == was_state


# --- demo mode (#107) ----------------------------------------------------------

var _demo_panel: Control


func _demo_enabled() -> bool:
	return DemoModeScript.is_demo(OS.get_cmdline_user_args(),
		OS.has_feature("demo"),
		bool(ProjectSettings.get_setting("demo/enabled", false)))


func _build_demo_end() -> void:
	var box := _centre_card("Demo Complete")
	_demo_panel = box.get_parent().get_parent().get_parent()
	var text := _make_label(box, DemoModeScript.end_screen_text(),
		20, Color(0.32, 0.27, 0.22))
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_button(box, "Wishlist on Steam", func() -> void:
		OS.shell_open(DemoModeScript.wishlist_url(
			str(ProjectSettings.get_setting("demo/wishlist_url", "")))))
	_make_button(box, "Back to title", func() -> void:
		_show_panel(_demo_panel, false, false)
		_quit_to_title())
	_make_button(box, "Quit", func() -> void: get_tree().quit())


func _show_demo_end() -> void:
	_show_panel(_summary_panel, false, false)
	_show_panel(_demo_panel, true)
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	audio.play("complete")


var _camera_path: RefCounted
var _path_playing: bool = false
var _path_time: float = 0.0


# --- support / logs (#130) -----------------------------------------------------

func _build_support_rows(box: VBoxContainer) -> void:
	var heading := _make_label(box, "Support", 22, Color(0.45, 0.16, 0.14))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var version := _make_label(box, LogCaptureScript.version_banner(
		SaveCloudScript.GAME_VERSION), 15, Color(0.45, 0.4, 0.35))
	version.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_make_button(box, "Open logs folder", func() -> void:
		if LogCaptureScript.open_logs_folder():
			_toast("Logs folder opened — attach godot.log to bug reports.")
		else:
			_toast("Logs live in: " + LogCaptureScript.log_dir_absolute()))


# --- privacy / analytics opt-in (#134) -----------------------------------------
# Off by default; turning it on asks first with the exact data list.
# No network sending exists yet (see analytics_opt_in.gd header).

func _build_privacy_rows(box: VBoxContainer) -> void:
	var heading := _make_label(box, "Privacy", 22, Color(0.45, 0.16, 0.14))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var check := CheckBox.new()
	check.text = "Share anonymous statistics & crash reports (opt-in)"
	check.set_pressed_no_signal(bool(settings.get("analytics_consent", false)))
	check.toggled.connect(func(on: bool) -> void:
		if on:
			check.set_pressed_no_signal(false)
			_show_confirm(AnalyticsOptInScript.consent_text(), func() -> void:
				settings["analytics_consent"] = true
				_save_settings()
				analytics.set_consent(true)
				check.set_pressed_no_signal(true)
				_toast("Thanks — anonymous stats on. Off any time here."))
		else:
			settings["analytics_consent"] = false
			_save_settings()
			analytics.set_consent(false)
			_toast("Stats off — queued data deleted."))
	box.add_child(check)
