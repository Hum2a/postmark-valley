# Main — Postmark Valley game flow.
# Title -> daily parcel round -> return to post office -> day summary ->
# next day. Seasons change the routes; villagers chat; trust opens the
# garden gate. Run with `-- --autotest` for a headless check of the loop.
extends Node3D

const SAVE_PATH: String = "user://savegame.json"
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
var audio: Node
var bike: CharacterBody3D
var village: Dictionary = {}
var sun: DirectionalLight3D
var environment: Environment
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
	audio = AudioManagerScript.new()
	for node in [season_manager, delivery_manager, day_cycle, dialogue, audio]:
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
	bike.bell_rung.connect(_on_bell)
	_apply_season()
	_refresh_markers()
	_autotest = "--autotest" in OS.get_cmdline_user_args() or "--autotest" in OS.get_cmdline_args()
	if _autotest:
		# The autotest drives the real flow: title first, then start.
		pass
	else:
		audio.start_music()


func _place_bike_at_spawn() -> void:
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


func _add_keys(action_name: String, keys: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for keycode in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		InputMap.action_add_event(action_name, ev)


func _input(event: InputEvent) -> void:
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
	_title_panel.visible = false
	_pause_panel.visible = false
	_summary_panel.visible = false
	bike.set("controls_enabled", true)
	day_cycle.set("paused", false)
	_round_started_at = _elapsed
	audio.start_music()
	audio.play("click")
	_toast("Day %d — %s. Pick up today's parcels at the post office." % [
		day_cycle.day, season_manager.season_name()])
	_refresh_markers()


func new_game() -> void:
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
	day_cycle.day += 1
	day_cycle.time_of_day = 8.0
	# The season turns every three days, so routes keep changing.
	if day_cycle.day > 1 and (day_cycle.day - 1) % 3 == 0:
		season_manager.set_season((season_manager.current_season + 1) % 4)
	delivery_manager.start_day(day_cycle.day)
	_place_bike_at_spawn()
	state = GameState.PLAYING
	_summary_panel.visible = false
	bike.set("controls_enabled", true)
	day_cycle.set("paused", false)
	_round_started_at = _elapsed
	save_game()
	audio.play("complete")
	_toast("Day %d — %s. New parcels are waiting at the post office." % [
		day_cycle.day, season_manager.season_name()])
	_apply_season()
	_refresh_markers()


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
		_pause_panel.visible = true
		bike.set("controls_enabled", false)
		day_cycle.set("paused", true)
		_sync_audio_controls()
		audio.play("click")
	elif not paused and state == GameState.PAUSED:
		state = GameState.PLAYING
		_pause_panel.visible = false
		bike.set("controls_enabled", not _dialogue_open)
		day_cycle.set("paused", false)
		audio.play("click")


func _show_summary() -> void:
	state = GameState.SUMMARY
	bike.set("controls_enabled", false)
	day_cycle.set("paused", true)
	var minutes := int((_elapsed - _round_started_at) / 60.0)
	var seconds := int(_elapsed - _round_started_at) % 60
	_summary_label.text = "Day %d complete!\n\nParcels delivered: %d\nRound time: %d:%02d\nFinished at: %s\nVillage trust: %d\nTotal deliveries: %d\n\nTomorrow: %s" % [
		day_cycle.day, delivery_manager.delivered_count(), minutes, seconds,
		day_cycle.time_string(), delivery_manager.trust,
		delivery_manager.total_delivered_ever,
		", ".join(delivery_manager.targets_for_day(day_cycle.day + 1).map(
			func(id: String) -> String: return delivery_manager.home_name(id)))]
	_summary_panel.visible = true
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
				audio.play("deliver")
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
	_dialogue_text.text = dialogue.next_line(person_id, delivery_manager.garden_shortcut_open)
	_dialogue_panel.visible = true
	bike.set("controls_enabled", false)
	audio.play("click")


func _close_dialogue() -> void:
	_dialogue_open = false
	_dialogue_panel.visible = false
	if state == GameState.PLAYING:
		bike.set("controls_enabled", true)


func _on_parcels_picked_up(_count: int) -> void:
	_refresh_markers()


func _on_parcel_delivered(_home_id: String, _delivered: int, _total: int) -> void:
	_refresh_markers()


func _on_all_delivered() -> void:
	_refresh_markers()


func _on_trust_unlocked() -> void:
	audio.play("gate")


func _on_season_changed(_new_season: int) -> void:
	_apply_season()


func _on_bell() -> void:
	audio.play("bell")
	# Villagers look up when the bell rings nearby.
	for person_id in village["npcs"].keys():
		var npc: Dictionary = village["npcs"][person_id]
		if bike.global_position.distance_to(npc["position"]) < 9.0:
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
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)
	var env_node := WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.62, 0.78, 0.92)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.8, 0.85)
	environment.ambient_light_energy = 0.55
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.75, 0.83, 0.92)
	environment.fog_density = 0.0016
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
	var ground_colours: Array = [Color(0.44, 0.66, 0.35), Color(0.4, 0.63, 0.32),
		Color(0.58, 0.58, 0.32), Color(0.9, 0.92, 0.96)]
	(village["ground_material"] as StandardMaterial3D).albedo_color = ground_colours[season]
	var path_colours: Array = [Color(0.76, 0.64, 0.45), Color(0.78, 0.66, 0.46),
		Color(0.72, 0.58, 0.4), Color(0.88, 0.89, 0.92)]
	(village["path_material"] as StandardMaterial3D).albedo_color = path_colours[season]
	(village["river_material"] as StandardMaterial3D).albedo_color = \
		Color(0.55, 0.72, 0.88, 0.95) if season == SeasonManagerScript.Season.WINTER \
		else Color(0.28, 0.55, 0.82, 0.92)


func _update_sky_and_lamps() -> void:
	day_cycle.apply_to_sun(sun)
	var daylight: float = clampf(sin(day_cycle.sun_angle()), 0.0, 1.0)
	var hour: float = day_cycle.time_of_day
	var dusk := clampf(1.0 - minf(absf(hour - 18.2), absf(hour - 6.2)) / 1.6, 0.0, 1.0)
	var day_sky := Color(0.55, 0.75, 0.94)
	var night_sky := Color(0.05, 0.08, 0.18)
	var sky := night_sky.lerp(day_sky, daylight).lerp(Color(0.98, 0.62, 0.42), dusk * 0.55)
	environment.background_color = sky
	environment.fog_light_color = sky
	environment.ambient_light_energy = lerpf(0.13, 0.55, daylight)
	environment.ambient_light_color = Color(0.45, 0.52, 0.72).lerp(Color(0.78, 0.82, 0.86), daylight)
	var lamps_on := daylight < 0.32
	for light in village["lamp_lights"]:
		(light as OmniLight3D).light_energy = 1.5 if lamps_on else 0.0
	(village["lamp_globe_material"] as StandardMaterial3D).emission_energy_multiplier = \
		2.2 if lamps_on else 0.15
	(village["window_material"] as StandardMaterial3D).emission_energy_multiplier = \
		1.6 if lamps_on else 0.0
	bike.call("set_headlamp", lamps_on and state == GameState.PLAYING)


# --- per-frame -------------------------------------------------------------------

func _process(delta: float) -> void:
	_elapsed += delta
	_update_sky_and_lamps()
	_update_bike_speed_multiplier()
	_animate_world(delta)
	_update_hud()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.text = ""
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
	# Gate swings open once trust is earned.
	var target_angle := deg_to_rad(-105.0) if delivery_manager.garden_shortcut_open else 0.0
	_gate_angle = lerpf(_gate_angle, target_angle, clampf(delta * 2.5, 0.0, 1.0))
	(village["garden_gate"] as Node3D).rotation.y = _gate_angle
	# Markers bob; clouds drift; villagers idle and face you when close.
	var bob := sin(_elapsed * 2.4) * 0.18
	var markers: Dictionary = village["parcel_markers"]
	for home_id in markers.keys():
		var marker := markers[home_id] as Node3D
		if marker.visible:
			marker.position.y = float(marker.get_meta("base_y", 0.0)) + bob
	var pickup := village["pickup_marker"] as Node3D
	if pickup.visible:
		pickup.position.y = float(pickup.get_meta("base_y", 0.0)) + bob
	for cloud in village["clouds"]:
		var c := cloud as Node3D
		c.position.x += delta * 0.55
		if c.position.x > 95.0:
			c.position.x = -95.0
	for person_id in village["npcs"].keys():
		var npc: Dictionary = village["npcs"][person_id]
		var node := npc["node"] as Node3D
		node.position.y = absf(sin(_elapsed * 2.0 + float(person_id.hash() % 7))) * 0.045
		var to_bike: Vector3 = bike.global_position - node.global_position
		to_bike.y = 0.0
		if to_bike.length() < 9.0 and to_bike.length() > 0.1:
			var target_yaw := atan2(-to_bike.x, -to_bike.z)
			node.rotation.y = lerp_angle(node.rotation.y, target_yaw, clampf(delta * 4.0, 0.0, 1.0))


func _update_bike_speed_multiplier() -> void:
	var hill_centre: Vector3 = village["hill_centre"]
	var radius: float = village["hill_radius"]
	if bike.global_position.distance_to(hill_centre) < radius:
		bike.set("speed_multiplier", season_manager.route_speed_multiplier("hill_path"))
	else:
		bike.set("speed_multiplier", 1.0)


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


func _build_title() -> void:
	var box := _centre_card("Postmark Valley")
	_title_panel = box.get_parent().get_parent().get_parent()
	var sub := _make_label(box, "A cosy village postman game.\nRide the round, deliver the parcels,\nwatch the seasons change the routes.",
		20, Color(0.32, 0.27, 0.22))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_make_button(box, "Start new game", func() -> void: new_game())
	_continue_button = _make_button(box, "Continue", func() -> void: continue_game())
	_continue_button.visible = FileAccess.file_exists(SAVE_PATH)
	var controls := _make_label(box,
		"W/S or arrow keys ride  •  A/D steer  •  Space brake\nE interact  •  B bell  •  R back to post office  •  Esc pause  •  M mute",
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
	_make_button(box, "Restart today", func() -> void: restart_day())
	_make_button(box, "Change season (test)", func() -> void:
		season_manager.cycle_season()
		_toast("Season: %s" % season_manager.season_name()))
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
	_make_button(box, "Quit to title", func() -> void:
		_pause_panel.visible = false
		state = GameState.TITLE
		bike.set("controls_enabled", false)
		day_cycle.set("paused", true)
		_continue_button.visible = FileAccess.file_exists(SAVE_PATH)
		_title_panel.visible = true)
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
	_toast_timer = 4.5


func _update_hud() -> void:
	var hud_visible := state == GameState.PLAYING
	_status_panel.visible = hud_visible
	_objective_panel.visible = hud_visible
	_hint_label.visible = hud_visible
	_status_label.text = "Day %d  •  %s  •  %s\nParcels: %d  •  Delivered: %d/%d\nTrust: %d  •  %s km/h" % [
		day_cycle.day, day_cycle.time_string(), season_manager.season_name(),
		delivery_manager.parcels_in_satchel, delivery_manager.delivered_count(),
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
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not open save file for writing.")
		return false
	file.store_string(JSON.stringify(state_data))
	file.close()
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
			# Respawn returns to the post office.
			_teleport_bike(Vector3(40, 0, 40))
			_respawn()
			_autotest_check(bike.global_position.distance_to(Vector3(0, 0, -8.5)) < 2.0,
				"respawn returns to the post office")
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
					print("AUTOTEST PASS — full game loop verified (%d checks)" % _autotest_count)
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
