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
const QualityPresetsScript := preload("res://scripts/quality_presets.gd")
# MUD-178 split: focused modules driving this node via a weak ref (`g`).
const HudScript := preload("res://scripts/ui/hud.gd")
const WorldPresentationScript := preload("res://scripts/systems/world_presentation.gd")
const MainAutotestScript := preload("res://scripts/tests/main_autotest.gd")

# Game modes (MUD-197). CUTSCENE = dialogue/story moments (input is
# restricted so nothing leaks through), ENDING = the final-day summary,
# FREE_ROAM = riding after the ending with no round to finish.
enum GameState { TITLE, PLAYING, PAUSED, SUMMARY, CUTSCENE, ENDING, FREE_ROAM }

# Allowed moves between modes. Anything not listed is refused (and warned
# about) by set_state(), so a stray call can't strand the player.
const STATE_TRANSITIONS: Dictionary = {
	GameState.TITLE: [GameState.PLAYING],
	GameState.PLAYING: [GameState.PAUSED, GameState.SUMMARY, GameState.CUTSCENE,
		GameState.ENDING, GameState.TITLE],
	GameState.PAUSED: [GameState.PLAYING, GameState.FREE_ROAM, GameState.TITLE],
	GameState.SUMMARY: [GameState.PLAYING, GameState.ENDING, GameState.FREE_ROAM,
		GameState.TITLE],
	GameState.CUTSCENE: [GameState.PLAYING, GameState.FREE_ROAM, GameState.PAUSED],
	GameState.ENDING: [GameState.FREE_ROAM, GameState.PLAYING, GameState.TITLE],
	GameState.FREE_ROAM: [GameState.PAUSED, GameState.CUTSCENE, GameState.TITLE,
		GameState.PLAYING],
}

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
var _state_before_cutscene: int = GameState.PLAYING


func can_transition(to_state: int) -> bool:
	return to_state == state or STATE_TRANSITIONS.get(state, []).has(to_state)


func set_state(to_state: int) -> bool:
	if not can_transition(to_state):
		push_warning("Refused game state change %d -> %d" % [state, to_state])
		return false
	state = to_state
	return true


# Riding modes share HUD, prompts, pickups and headlamp behaviour.
func is_riding() -> bool:
	return state == GameState.PLAYING or state == GameState.FREE_ROAM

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
# Accessibility settings (#263/#265/#266), persisted in the same
# user://settings.json as the audio settings.
const SETTINGS_PATH: String = "user://settings.json"
const TEXT_SCALES: Array[float] = [1.0, 1.25, 1.5]
# Keyboard defaults; controller bindings are added separately and stay.
const DEFAULT_KEY_BINDINGS: Dictionary = {
	"pedal_forward": [KEY_W, KEY_UP],
	"pedal_back": [KEY_S, KEY_DOWN],
	"steer_left": [KEY_A, KEY_LEFT],
	"steer_right": [KEY_D, KEY_RIGHT],
	"brake": [KEY_SPACE],
	"interact": [KEY_E, KEY_ENTER],
	"bell": [KEY_B],
	"pause_game": [KEY_ESCAPE, KEY_P],
	"respawn": [KEY_R],
	"mute": [KEY_M],
	"save_game": [KEY_F5],
	"load_game": [KEY_F9],
}
# Actions shown on the controls screen, in display order: [action, label].
const REMAPPABLE_ACTIONS: Array = [
	["pedal_forward", "Pedal forward"],
	["pedal_back", "Pedal back / reverse"],
	["steer_left", "Steer left"],
	["steer_right", "Steer right"],
	["brake", "Brake"],
	["interact", "Interact / talk"],
	["bell", "Ring bell"],
	["pause_game", "Pause"],
	["respawn", "Back on the road"],
	["mute", "Mute"],
	["save_game", "Save game"],
	["load_game", "Load game"],
]
var reduce_motion_enabled: bool = false
var captions_enabled: bool = false
var text_scale: float = 1.0
var key_bindings: Dictionary = {}  # action -> Array of physical keycodes
var _caption_label: Label
var _caption_timer: float = 0.0
var current_quality: String = QualityPresetsScript.DEFAULT_NAME
var _quality_button: Button
var _reduce_motion_check: CheckBox
var _captions_check: CheckBox
var _text_size_button: Button
var _controls_panel: Control
var _control_buttons: Dictionary = {}  # action -> Button
var _rebinding_action: String = ""
var _dialogue_open: bool = false
var _round_started_at: float = 0.0
var _elapsed: float = 0.0
var _gate_angle: float = 0.0
var _late_warned_day: int = -1
var _safe_spots: Array = []  # [{pos, yaw}] recent safe road spots (MUD-163)
var _safe_timer: float = 0.0
var current_slot: int = 1
var _play_time: float = 0.0
var _play_time_by_day: Dictionary = {}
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

var _ui: RefCounted = HudScript.new(self)
var _world: RefCounted = WorldPresentationScript.new(self)
var _autotest_driver: RefCounted = MainAutotestScript.new(self)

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
	var measure_startup := "--startup-benchmark" in OS.get_cmdline_user_args()
	seed(20261212)
	_setup_input()
	_load_accessibility_settings()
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
	var village_start := Time.get_ticks_usec() if measure_startup else 0
	village = builder.build(self)
	var village_usec := Time.get_ticks_usec() - village_start if measure_startup else 0
	bike = BIKE_SCENE.instantiate()
	bike.name = "PlayerBike"
	add_child(bike)
	_place_bike_at_spawn()
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	_setup_ui()
	bike.set("reduce_motion", reduce_motion_enabled)
	apply_quality(current_quality)
	audio.connect("caption_cue", show_caption)
	_ui._sync_accessibility_controls()
	season_manager.season_changed.connect(_on_season_changed)
	delivery_manager.parcels_picked_up.connect(_on_parcels_picked_up)
	delivery_manager.parcel_delivered.connect(_on_parcel_delivered)
	delivery_manager.all_delivered.connect(_on_all_delivered)
	delivery_manager.trust_unlocked.connect(_on_trust_unlocked)
	delivery_manager.unlock_gained.connect(_on_unlock_gained)
	requests.request_completed.connect(_on_request_completed)
	requests.request_advanced.connect(func(_id: String, text: String) -> void:
		_toast(tr("Request: ") + text))
	collectibles.stamp_collected.connect(func(_id: String, stamp_name: String,
			found: int, total: int) -> void:
		_toast(tr("★ Lost stamp found: %s (%d of %d)") % [stamp_name, found, total])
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
	if measure_startup:
		print("STARTUP village_usec=%d title_ready_usec=%d" % [village_usec, Time.get_ticks_usec()])
		# A headless launch has no rendered frame. Preserve the existing setup
		# probe, but on a real display also wait until the first frame is drawn.
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			print("STARTUP first_rendered_frame_usec=%d gpu=%s" % [
				Time.get_ticks_usec(), RenderingServer.get_video_adapter_name()])
		get_tree().quit()


# --- scripts/ui/hud.gd (MUD-178 split; wrappers keep call sites unchanged) ---

func _show_panel(panel: Control, show: bool, animate: bool = true) -> void:
	_ui._show_panel(panel, show, animate)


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
	for action_name in DEFAULT_KEY_BINDINGS:
		_add_keys(action_name, DEFAULT_KEY_BINDINGS[action_name])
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


# --- accessibility settings (#263 reduce motion/text, #265 captions,
# #266 remappable keys) -------------------------------------------------------
# All four live in user://settings.json next to the audio keys; saving
# merges into the file so neither side clobbers the other.

func _load_accessibility_settings() -> void:
	key_bindings.clear()
	for action_name in DEFAULT_KEY_BINDINGS:
		key_bindings[action_name] = DEFAULT_KEY_BINDINGS[action_name].duplicate()
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	reduce_motion_enabled = bool(parsed.get("reduce_motion", false))
	var saved_quality: Variant = parsed.get("graphics_quality", "")
	if str(saved_quality) == "" and typeof(parsed.get("graphics")) == TYPE_DICTIONARY:
		saved_quality = parsed["graphics"].get("quality", "")
	current_quality = QualityPresetsScript.normalized(str(saved_quality))
	captions_enabled = bool(parsed.get("captions", false))
	text_scale = _nearest_text_scale(float(parsed.get("text_scale", 1.0)))
	var saved: Variant = parsed.get("key_bindings", {})
	if typeof(saved) == TYPE_DICTIONARY:
		for action_name in DEFAULT_KEY_BINDINGS:
			var keys: Variant = saved.get(action_name, null)
			if typeof(keys) == TYPE_ARRAY and not keys.is_empty():
				var codes: Array = []
				for keycode in keys:
					codes.append(int(keycode))
				key_bindings[action_name] = codes
				_apply_key_binding(action_name)


func _save_accessibility_settings() -> void:
	var data: Dictionary = {}
	if FileAccess.file_exists(SETTINGS_PATH):
		var existing := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
		if existing:
			var parsed: Variant = JSON.parse_string(existing.get_as_text())
			existing.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				data = parsed
	data["reduce_motion"] = reduce_motion_enabled
	data["graphics_quality"] = current_quality
	data["captions"] = captions_enabled
	data["text_scale"] = text_scale
	data["key_bindings"] = key_bindings
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		file.close()


func _nearest_text_scale(value: float) -> float:
	var best := TEXT_SCALES[0]
	for scale in TEXT_SCALES:
		if absf(scale - value) < absf(best - value):
			best = scale
	return best


func set_reduce_motion(on: bool) -> void:
	reduce_motion_enabled = on
	if bike:
		bike.set("reduce_motion", on)
	_save_accessibility_settings()
	if _hud:
		_ui._sync_accessibility_controls()


func set_captions(on: bool) -> void:
	captions_enabled = on
	if not on and _caption_label:
		_caption_label.visible = false
		_caption_timer = 0.0
	_save_accessibility_settings()
	if _hud:
		_ui._sync_accessibility_controls()


func set_text_scale(scale: float) -> void:
	text_scale = _nearest_text_scale(scale)
	if _hud:
		_ui.apply_text_scale()
		_ui._sync_accessibility_controls()
	_save_accessibility_settings()


func cycle_text_scale() -> void:
	var index := TEXT_SCALES.find(text_scale)
	set_text_scale(TEXT_SCALES[(index + 1) % TEXT_SCALES.size()])


# Graphics quality presets (#59/#60, restored #330). apply_quality()
# changes the live renderer only — it never writes settings, so the
# performance benchmark can force Low without touching the player's
# saved choice. set_quality() is the player-facing path: apply + save.
func apply_quality(preset_name: String) -> void:
	current_quality = QualityPresetsScript.normalized(preset_name)
	var preset: Dictionary = QualityPresetsScript.preset_for(current_quality)
	RenderingServer.directional_shadow_atlas_set_size(
		int(preset["shadow_atlas"]), true)
	var viewport := get_viewport()
	if viewport:
		viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X,
			Viewport.MSAA_4X, Viewport.MSAA_8X][clampi(
				[0, 2, 4, 8].find(int(preset["msaa"])), 0, 3)]
		viewport.scaling_3d_scale = float(preset["render_scale"])
	if sun:
		sun.shadow_blur = float(preset["shadow_blur"])
		sun.directional_shadow_max_distance = float(preset["shadow_distance"])
	if environment:
		environment.glow_enabled = bool(preset["glow"])
	if village.has("seasonal_particles"):
		for key in village["seasonal_particles"]:
			var node: Node = village["seasonal_particles"][key]
			if node is CPUParticles3D:
				var particles := node as CPUParticles3D
				if not particles.has_meta("base_amount"):
					particles.set_meta("base_amount", particles.amount)
				particles.amount = maxi(1, int(round(
					float(particles.get_meta("base_amount"))
					* float(preset["particle_ratio"]))))
	if village.has("grass"):
		(village["grass"] as Node3D).visible = bool(preset["grass"]) \
			and season_manager.current_season != SeasonManagerScript.Season.WINTER
	if _hud:
		_ui._sync_accessibility_controls()


func set_quality(preset_name: String) -> void:
	apply_quality(preset_name)
	_save_accessibility_settings()


func cycle_quality() -> void:
	var index := QualityPresetsScript.NAMES.find(current_quality)
	set_quality(QualityPresetsScript.NAMES[
		(index + 1) % QualityPresetsScript.NAMES.size()])


func show_caption(text: String) -> void:
	# #265: one small line at the bottom of the screen for a couple of
	# seconds. Off means nothing ever appears here.
	if not captions_enabled or _caption_label == null:
		return
	_caption_label.text = text
	_caption_label.visible = true
	_caption_timer = 2.5


func _apply_key_binding(action_name: String) -> void:
	# Replace only the keyboard events; controller bindings stay put.
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			InputMap.action_erase_event(action_name, ev)
	_add_keys(action_name, key_bindings.get(action_name, []))


func rebind_action(action_name: String, physical_keycode: int) -> void:
	if not DEFAULT_KEY_BINDINGS.has(action_name) or physical_keycode == KEY_NONE:
		return
	# A key can only do one job: take it off any other action first.
	for other in key_bindings:
		if other != action_name and key_bindings[other].has(physical_keycode):
			key_bindings[other].erase(physical_keycode)
			_apply_key_binding(other)
	key_bindings[action_name] = [physical_keycode]
	_apply_key_binding(action_name)
	_save_accessibility_settings()
	if _hud:
		_ui._refresh_controls_ui()


func reset_key_bindings() -> void:
	for action_name in DEFAULT_KEY_BINDINGS:
		key_bindings[action_name] = DEFAULT_KEY_BINDINGS[action_name].duplicate()
		_apply_key_binding(action_name)
	_save_accessibility_settings()
	if _hud:
		_ui._refresh_controls_ui()


func binding_text(action_name: String) -> String:
	var names: Array[String] = []
	for keycode in key_bindings.get(action_name, []):
		names.append(OS.get_keycode_string(int(keycode)))
	return " / ".join(names) if not names.is_empty() else tr("(unbound)")


func _input(event: InputEvent) -> void:
	# Controls screen (#266): while waiting for a key, the next key press
	# becomes the binding (Esc cancels). Nothing else sees that press.
	if _rebinding_action != "" and event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			var action_name := _rebinding_action
			_rebinding_action = ""
			if key_event.physical_keycode != KEY_ESCAPE:
				rebind_action(action_name, key_event.physical_keycode)
			elif _hud:
				_ui._refresh_controls_ui()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_last_input_was_pad = true
	elif event is InputEventKey:
		_last_input_was_pad = false
	if event.is_action_pressed("mute"):
		var now_muted: bool = audio.toggle_muted()
		_sync_audio_controls()
		_toast(tr("Sound off") if now_muted else tr("Sound on"))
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
					_toast(tr("Game saved."))
					audio.play("click")
			elif event.is_action_pressed("load_game"):
				if load_game():
					_toast(tr("Game loaded."))
		GameState.PAUSED:
			if event.is_action_pressed("pause_game"):
				_set_paused(false)
		GameState.SUMMARY, GameState.ENDING:
			if event.is_action_pressed("interact"):
				start_next_day()
		GameState.CUTSCENE:
			# Only advancing/closing the moment is allowed: no bell, save,
			# respawn or pause leaking through a cutscene.
			if event.is_action_pressed("interact"):
				_interact()
		GameState.FREE_ROAM:
			if event.is_action_pressed("pause_game"):
				_set_paused(true)
			elif event.is_action_pressed("interact"):
				_interact()
			elif event.is_action_pressed("bell"):
				bike.call("ring_bell")
			elif event.is_action_pressed("respawn"):
				_respawn()


# --- game flow -----------------------------------------------------------------

func start_game() -> void:
	# New round from wherever the state currently is (title screen entry).
	set_state(GameState.PLAYING)
	_show_panel(_title_panel, false)
	_show_panel(_pause_panel, false, false)
	_show_panel(_summary_panel, false)
	bike.set("controls_enabled", true)
	day_cycle.set("paused", false)
	_round_started_at = _elapsed
	audio.start_music()
	audio.play("click")
	_maybe_open_sorting()
	var beat := story_beat(day_cycle.day)
	_toast(tr(str(beat.get("toast", tr("%s - %s. Pick up today's parcels at the post office.") % [
		day_cycle.calendar_text(), season_manager.season_name()]))))
	_refresh_markers()


func new_game() -> void:
	_play_time = 0.0
	_play_time_by_day.clear()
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
		_toast(tr("Welcome back — day %d, %s.") % [day_cycle.day, season_manager.season_name()])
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
		_toast(tr("Free roam — the valley is yours, postman."))
	elif not free_roam:
		day_cycle.day += 1
	day_cycle.time_of_day = 8.0
	# The season turns overnight on the story schedule (MUD-185 data).
	season_manager.apply_schedule_for_day(day_cycle.day)
	delivery_manager.start_day(day_cycle.day)
	_place_bike_at_spawn()
	set_state(GameState.FREE_ROAM if free_roam else GameState.PLAYING)
	_show_panel(_summary_panel, false)
	bike.set("controls_enabled", true)
	day_cycle.set("paused", false)
	_round_started_at = _elapsed
	sorting_done_today = false
	autosave("day_start")
	audio.play("complete")
	_maybe_open_sorting()
	var beat := story_beat(day_cycle.day)
	_toast(tr(str(beat.get("toast", tr("%s — %s. New parcels are waiting at the post office.") % [
		day_cycle.calendar_text(), season_manager.season_name()]))))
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
		return tr("Tutorial: ride with W/S + A/D, steer to the post office, press %s to pick up parcels.") % prompt_glyph()
	if not delivery_manager.is_round_complete():
		return tr("Tutorial: follow the compass arrow to each cottage, press %s at the door.") % prompt_glyph()
	return tr("Tutorial: round done — ride back to the post office to finish the day.")


func credits_text() -> String:
	return tr("POSTMARK VALLEY\n\nA cosy delivery week by Humza and Turtwig.\nVillage, bike and residents built in Godot 4.\nMusic and sounds: original synthesis.\nThanks for riding the round.")


func _show_ending() -> void:
	set_state(GameState.ENDING)
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	_summary_label.text = tr("Sunday evening — the final delivery.\n\nA whole magical year in one week.\n%d deliveries, village trust %d, %d stamps found.\n\nThe valley lights its windows for you, postman.\n\n%s\n\nPress on for free roam — no rounds, no clock, just the valley.") % [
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
	_toast(tr("Day %d, fresh start. Parcels are at the post office.") % day_cycle.day)


func _set_paused(paused: bool) -> void:
	if paused and is_riding():
		_state_before_cutscene = state
		set_state(GameState.PAUSED)
		if _journal_label:
			_journal_label.text = delivery_manager.journal_text() + "\n" + requests.journal_text() + "\n" + collectibles.album_summary()
			if OS.is_debug_build():
				_journal_label.text += "\n\n" + debug_play_time_summary()
		_show_panel(_pause_panel, true)
		bike.set("controls_enabled", false)
		day_cycle.set("paused", true)
		_sync_audio_controls()
		audio.play("click")
	elif not paused and state == GameState.PAUSED:
		set_state(GameState.FREE_ROAM if free_roam else GameState.PLAYING)
		_show_panel(_pause_panel, false)
		bike.set("controls_enabled", not _dialogue_open)
		day_cycle.set("paused", false)
		audio.play("click")


func _show_summary() -> void:
	set_state(GameState.SUMMARY)
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	var minutes := int((_elapsed - _round_started_at) / 60.0)
	var seconds := int(_elapsed - _round_started_at) % 60
	var tomorrow_text := tr("the ending") if day_cycle.is_final_day() else ", ".join(
		delivery_manager.targets_for_day(day_cycle.day + 1).map(
			func(id: String) -> String: return delivery_manager.home_name(id)))
	_summary_label.text = tr("%s complete! (%d day(s) left in the week)\n\nParcels delivered: %d\nRound time: %d:%02d\nFinished at: %s\nVillage trust: %d\nTotal deliveries: %d\n\nTomorrow: %s") % [
		day_cycle.calendar_text(), day_cycle.days_left(), delivery_manager.delivered_count(), minutes, seconds,
		day_cycle.time_string(), delivery_manager.trust,
		delivery_manager.total_delivered_ever, tomorrow_text]
	_show_panel(_summary_panel, true)
	audio.play("complete")
	autosave("summary")


func _record_safe_spot() -> void:
	# Safe = on the ground, not pressed on a wall, inside the village.
	if not is_riding() or not bike.is_on_floor() or bike.is_on_wall():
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
		_toast(tr("Back at the post office."))
	else:
		bike.global_position = (spot["pos"] as Vector3) + Vector3(0, 0.4, 0)
		bike.rotation = Vector3(0, float(spot["yaw"]), 0)
		bike.set("speed", 0.0)
		bike.velocity = Vector3.ZERO
		bike.call("snap_camera_behind")  # also resets physics interpolation
		bike.reset_physics_interpolation()
		_toast(tr("Back on the road."))
	audio.play("click")


# --- objectives & interaction --------------------------------------------------

func objective() -> Dictionary:
	# {text, position, kind} — the one thing the compass points at. The
	# ◆/▼ glyph matches the world marker's shape (#264), so the HUD and
	# the marker agree without relying on colour.
	if delivery_manager.is_round_complete():
		return {"text": "◆ " + tr("Round done! Return to the post office"),
			"position": village["pickup_point"], "kind": "return"}
	if delivery_manager.can_pick_up():
		return {"text": "◆ " + tr("Pick up %d parcels at the post office") % delivery_manager.parcels_total(),
			"position": village["pickup_point"], "kind": "pickup"}
	var best_id := ""
	var best_dist := INF
	for home_id in delivery_manager.remaining_targets():
		var point: Vector3 = village["delivery_points"][home_id]
		var dist := bike.global_position.distance_to(point)
		if dist < best_dist:
			best_dist = dist
			best_id = home_id
	if best_id != "":
		return {"text": "▼ " + tr("Deliver %s to %s (%s) — %d left") % [
			delivery_manager.mail_display(best_id),
			delivery_manager.home_name(best_id), delivery_manager.resident_name(best_id),
			delivery_manager.remaining_targets().size()],
			"position": village["delivery_points"][best_id], "kind": "deliver"}
	return {"text": tr("Explore the village"), "position": village["pickup_point"],
		"kind": "explore"}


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
		return {"interact": "Ⓐ", "bell": "Ⓧ", "pause": "☰", "brake": tr("LT")}.get(action, "Ⓐ")
	return {"interact": "E", "bell": "B", "pause": tr("Esc"), "brake": tr("Space")}.get(action, "E")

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
				"prompt": tr("%s — Sort today's mail at the post office") % glyph})
		else:
			candidates.append({"kind": "pickup", "position": pickup,
				"prompt": tr("%s — Pick up today's parcels at the post office") % glyph})
	elif delivery_manager.is_round_complete():
		candidates.append({"kind": "return", "position": pickup,
			"prompt": tr("%s — Finish the round at the post office") % glyph})
	for home_id in village["delivery_points"].keys():
		var point: Vector3 = village["delivery_points"][home_id]
		if delivery_manager.can_deliver(home_id):
			candidates.append({"kind": "deliver", "id": home_id, "position": point,
				"prompt": tr("%s — Deliver %s to %s") % [glyph,
					delivery_manager.mail_display(home_id),
					delivery_manager.home_name(home_id)]})
		else:
			candidates.append({"kind": "inspect", "id": home_id, "position": point,
				"prompt": tr("%s — Inspect the %s post box") % [glyph,
					delivery_manager.home_name(home_id)]})
	for person_id in village["npcs"].keys():
		var npc: Dictionary = village["npcs"][person_id]
		candidates.append({"kind": "npc", "id": person_id, "position": npc["position"],
			"prompt": tr("%s — Chat with %s") % [glyph, npc["name"]]})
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
				_toast(tr("Parcels collected! Follow the compass to each cottage."))
		"return":
			_show_summary()
		"deliver":
			var home_id: String = target["id"]
			if delivery_manager.deliver(home_id):
				audio.play("deliver")
				if delivery_manager.last_unlock_text != "":
					_toast(tr("Delivered to %s! %s.") % [
						delivery_manager.home_name(home_id),
						delivery_manager.last_unlock_text])
					delivery_manager.last_unlock_text = ""
				_spawn_delivery_fx(home_id)
				if delivery_manager.total_delivered_ever == 1:
					_toast(tr("Delivered to %s! Mabel has opened the garden gate for you.") %
						delivery_manager.home_name(home_id))
				elif delivery_manager.is_round_complete():
					_toast(tr("Last parcel delivered! Head back to the post office."))
				else:
					_toast(tr("Delivered to %s. %d to go.") % [
						delivery_manager.home_name(home_id),
						delivery_manager.remaining_targets().size()])
		"npc":
			_open_dialogue(target["id"])
		"inspect":
			_toast(tr("The %s post box. %s") % [delivery_manager.home_name(target["id"]),
				tr("No mail for them today.") if not delivery_manager.todays_targets.has(target["id"])
				else tr("Already delivered — nicely done.")])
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
	if not is_riding():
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
	_state_before_cutscene = state
	set_state(GameState.CUTSCENE)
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
	if state == GameState.CUTSCENE:
		set_state(_state_before_cutscene)
	if is_riding():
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
	_toast(tr("Request complete! ") + reward_text)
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
			_toast(tr("%s waves at you.") % npc["name"])
			break


func _refresh_markers() -> void:
	_set_blocker_solid(village["garden_blocker"], not delivery_manager.garden_shortcut_open)
	var markers: Dictionary = village["parcel_markers"]
	for home_id in markers.keys():
		var show: bool = delivery_manager.todays_targets.has(home_id) \
			and not delivery_manager.delivered.get(home_id, false) \
			and delivery_manager.picked_up_today
		var marker := markers[home_id] as Node3D
		marker.visible = show
		# Label names the mail (icon + words), matching the objective text.
		(marker.get_meta("marker_label") as Label3D).text = "▼ %s %s" % [
			tr("DELIVER"), delivery_manager.mail_display(home_id)]
	var pickup_marker: Node3D = village["pickup_marker"]
	pickup_marker.visible = delivery_manager.can_pick_up() or delivery_manager.is_round_complete()
	(pickup_marker.get_meta("marker_label") as Label3D).text = "◆ " + (
		tr("RETURN") if delivery_manager.is_round_complete() else tr("PICK UP"))
	bike.call("set_mail_items", delivery_manager.satchel_mail(), delivery_manager.MAIL_TYPES)


# --- seasons, light, weather dressing -------------------------------------------

# --- scripts/systems/world_presentation.gd (MUD-178 split; wrappers keep call sites unchanged) ---

func _setup_lighting() -> void:
	_world._setup_lighting()


func _apply_season() -> void:
	_world._apply_season()


func _update_sky_and_lamps(delta: float = 1.0 / 60.0) -> void:
	_world._update_sky_and_lamps(delta)


# --- per-frame -------------------------------------------------------------------

func _record_play_time(delta: float) -> void:
	if not is_riding():
		return
	_play_time += delta
	var key := str(day_cycle.day)
	_play_time_by_day[key] = float(_play_time_by_day.get(key, 0.0)) + delta


func debug_play_time_summary() -> String:
	var lines := PackedStringArray(["Playtest timing (local)"])
	var days := _play_time_by_day.keys()
	days.sort_custom(func(a: String, b: String) -> bool: return int(a) < int(b))
	for key: String in days:
		var seconds := int(_play_time_by_day[key])
		lines.append("Day %s: %d:%02d" % [key, floori(seconds / 60.0), seconds % 60])
	if days.is_empty():
		lines.append("No per-day time recorded yet.")
	return "\n".join(lines)


func _restore_play_time_by_day(stored: Variant) -> void:
	_play_time_by_day.clear()
	if not stored is Dictionary:
		return
	for key: Variant in stored:
		var value: Variant = stored[key]
		if key is String and key.is_valid_int() and int(key) > 0 and key == str(int(key)):
			if (value is int or value is float) and is_finite(float(value)) and value >= 0:
				_play_time_by_day[key] = float(value)


func _process(delta: float) -> void:
	_elapsed += delta
	_record_play_time(delta)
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
	_ui._update_hud_throttled(delta)
	if _autosave_timer > 0.0:
		_autosave_timer -= delta
		if _autosave_icon:
			_autosave_icon.rotation = _elapsed * 6.0
			if _autosave_timer <= 0.0:
				_autosave_label.visible = false
				_autosave_icon.visible = false
				_autosave_icon.rotation = 0.0
	if _caption_timer > 0.0:
		_caption_timer -= delta
		if _caption_timer <= 0.0 and _caption_label:
			_caption_label.visible = false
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
		_toast(tr("Evening is drawing in — lamps are lit, take your time."))
	_check_stamp_pickups()
	if state == GameState.PLAYING and bike.global_position.distance_to(Vector3(0, 0, 2)) < 7.5:
		requests.handle_event({"type": "find", "place": "green"})
	if _autotest:
		_autotest_tick()


func villager_anim_state(person_id: String) -> String:
	return _world.villager_anim_state(person_id)


func _animate_world(delta: float) -> void:
	_world._animate_world(delta)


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
	return _ui._style(bg, radius)


func _make_label(parent: Node, text: String, size: int, colour: Color = Color(1, 0.98, 0.94)) -> Label:
	return _ui._make_label(parent, text, size, colour)


func _make_button(parent: Control, text: String, callable: Callable) -> Button:
	return _ui._make_button(parent, text, callable)


func _centre_card(title: String) -> VBoxContainer:
	return _ui._centre_card(title)


func _setup_ui() -> void:
	_ui._setup_ui()


func _build_sorting() -> void:
	_ui._build_sorting()


func _maybe_open_sorting() -> void:
	_ui._maybe_open_sorting()


func _open_sorting() -> void:
	_ui._open_sorting()


func _close_sorting() -> void:
	_ui._close_sorting()


func _try_sort(home_id: String, hole: String) -> void:
	_ui._try_sort(home_id, hole)


func _refresh_sorting_ui() -> void:
	_ui._refresh_sorting_ui()


func _build_title() -> void:
	_ui._build_title()


func _build_pause() -> void:
	_ui._build_pause()


func _build_summary() -> void:
	_ui._build_summary()


func _sync_audio_controls() -> void:
	_ui._sync_audio_controls()


func _toast(text: String) -> void:
	_ui._toast(text)


func _update_hud() -> void:
	_ui._update_hud()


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
		"play_time_by_day": _play_time_by_day,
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
		_toast(str(result.get("error", tr("No save file yet."))))
		return false
	var data: Dictionary = result["game"]
	_play_time = float(data.get("play_time", result.get("metadata", {}).get("play_time", 0.0)))
	_restore_play_time_by_day(data.get("play_time_by_day", {}))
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

# --- scripts/tests/main_autotest.gd (MUD-178 split; wrappers keep call sites unchanged) ---

func _autotest_tick() -> void:
	_autotest_driver._autotest_tick()


func _autotest_feel() -> void:
	_autotest_driver._autotest_feel()


func _autotest_bike_regressions() -> void:
	_autotest_driver._autotest_bike_regressions()


func _phys_elapsed(start_frame: int) -> float:
	return _autotest_driver._phys_elapsed(start_frame)


func _release_ride_actions() -> void:
	_autotest_driver._release_ride_actions()


func _autotest_check(ok: bool, what: String) -> void:
	_autotest_driver._autotest_check(ok, what)


func _spawn_delivery_fx(home_id: String) -> void:
	_world._spawn_delivery_fx(home_id)


func _spawn_delivery_pop(at: Vector3) -> void:
	_world._spawn_delivery_pop(at)

