# Main — wires the vertical slice together.
# Bike + village + parcels + NPC + seasons + day/night + save/load.
# Run with `-- --autotest` for a headless scripted check of the whole loop.
extends Node3D

const SAVE_PATH: String = "user://savegame.json"
const INTERACT_RANGE: float = 3.5
const BIKE_SCENE: PackedScene = preload("res://scenes/player_bike.tscn")

var season_manager: SeasonManager
var delivery_manager: DeliveryManager
var day_cycle: DayCycle
var dialogue: Dialogue
var bike: BikeController
var village: Dictionary = {}
var sun: DirectionalLight3D

var _status_label: Label
var _hint_label: Label
var _message_label: Label
var _message_timer: float = 0.0
var _autotest: bool = false
var _autotest_step: int = 0
var _autotest_wait: int = 0
var _autotest_failed: bool = false
var _feel_state: int = 0
var _feel_frame: int = 0
var _feel_yaw: float = 0.0
var _feel_max_y: float = 0.0
var _feel_min_y: float = 0.0
var _feel_climbed: bool = false
var _feel_blockers_checked: bool = false

func _ready() -> void:
	_setup_input()
	season_manager = SeasonManager.new()
	delivery_manager = DeliveryManager.new()
	day_cycle = DayCycle.new()
	dialogue = Dialogue.new()
	add_child(season_manager)
	add_child(delivery_manager)
	add_child(day_cycle)
	add_child(dialogue)

	_setup_lighting()
	var builder := VillageBuilder.new()
	add_child(builder)
	village = builder.build(self)

	# Scene, not .new(), so the exported feel numbers show in the Inspector.
	bike = BIKE_SCENE.instantiate() as BikeController
	bike.name = "PlayerBike"
	bike.position = Vector3(0, 0.3, -10)
	bike.rotation.y = PI  # face the village green
	add_child(bike)

	_setup_hud()
	season_manager.season_changed.connect(_on_season_changed)
	delivery_manager.parcels_picked_up.connect(_on_parcels_picked_up)
	delivery_manager.parcel_delivered.connect(_on_parcel_delivered)
	delivery_manager.all_delivered.connect(_on_all_delivered)
	delivery_manager.trust_unlocked.connect(_on_trust_unlocked)
	bike.bell_rung.connect(_on_bell)
	_apply_season()
	_show_message("Welcome to Postmark Valley! Pick up 3 parcels at the post office (E).")

	_autotest = "--autotest" in OS.get_cmdline_user_args() or "--autotest" in OS.get_cmdline_args()

func _setup_input() -> void:
	_add_key_action("pedal_forward", KEY_W)
	_add_key_action("pedal_back", KEY_S)
	_add_key_action("steer_left", KEY_A)
	_add_key_action("steer_right", KEY_D)
	_add_key_action("brake", KEY_SPACE)
	_add_key_action("interact", KEY_E)
	_add_key_action("bell", KEY_B)
	_add_key_action("cycle_season", KEY_C)
	_add_key_action("advance_time", KEY_N)
	_add_key_action("save_game", KEY_F5)
	_add_key_action("load_game", KEY_F9)

func _add_key_action(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action_name, ev)

func _setup_lighting() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	add_child(sun)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.78, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.85)
	env.ambient_light_energy = 0.6
	env_node.environment = env
	add_child(env_node)

func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_status_label = Label.new()
	_status_label.position = Vector2(16, 12)
	_status_label.add_theme_font_size_override("font_size", 20)
	layer.add_child(_status_label)
	_hint_label = Label.new()
	_hint_label.position = Vector2(16, 680)
	_hint_label.add_theme_font_size_override("font_size", 16)
	_hint_label.text = "W/S pedal  •  A/D steer  •  Space brake  •  E interact  •  B bell  •  C change season  •  N +2h  •  F5 save  •  F9 load"
	layer.add_child(_hint_label)
	_message_label = Label.new()
	_message_label.position = Vector2(16, 60)
	_message_label.add_theme_font_size_override("font_size", 22)
	layer.add_child(_message_label)

func _process(delta: float) -> void:
	day_cycle.apply_to_sun(sun)
	_update_bike_speed_multiplier()
	_update_hud()
	if _message_timer > 0.0:
		_message_timer -= delta
		if _message_timer <= 0.0:
			_message_label.text = ""
	if _autotest:
		_autotest_tick()

func _update_bike_speed_multiplier() -> void:
	# Hill path is slow in winter; everything else runs at full speed.
	var hill_centre: Vector3 = village["hill_centre"]
	var radius: float = village["hill_radius"]
	if bike.global_position.distance_to(hill_centre) < radius:
		bike.speed_multiplier = season_manager.route_speed_multiplier("hill_path")
	else:
		bike.speed_multiplier = 1.0

func _update_hud() -> void:
	var season_text: String = season_manager.season_name()
	_status_label.text = "Day %d  •  %s  •  %s  •  Parcels: %d  •  Delivered: %d/3  •  Trust: %d  •  %.0f km/h" % [
		day_cycle.day, day_cycle.time_string(), season_text,
		delivery_manager.parcels_in_satchel, delivery_manager.delivered_count(),
		delivery_manager.trust, bike.speed_kmh()]

func _show_message(text: String) -> void:
	_message_label.text = text
	_message_timer = 4.0

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("bell"):
		bike.ring_bell()
	elif event.is_action_pressed("cycle_season"):
		var s: int = season_manager.cycle_season()
		_show_message("Season: %s" % season_manager.season_name(s))
	elif event.is_action_pressed("advance_time"):
		day_cycle.advance_hours(2.0)
		_show_message("Time: %s, day %d" % [day_cycle.time_string(), day_cycle.day])
	elif event.is_action_pressed("save_game"):
		if save_game():
			_show_message("Game saved.")
	elif event.is_action_pressed("load_game"):
		if load_game():
			_show_message("Game loaded.")

func _nearest_interactable() -> Dictionary:
	# Returns {"kind": "pickup"|"deliver"|"npc", "id": String} or {}.
	var pos: Vector3 = bike.global_position
	var pickup: Vector3 = village["pickup_point"]
	if delivery_manager.can_pick_up() and pos.distance_to(pickup) < INTERACT_RANGE:
		return {"kind": "pickup"}
	var points: Dictionary = village["delivery_points"]
	for cottage_id in points.keys():
		var point: Vector3 = points[cottage_id]
		if delivery_manager.can_deliver(cottage_id) and pos.distance_to(point) < INTERACT_RANGE:
			return {"kind": "deliver", "id": cottage_id}
	var npc_pos: Vector3 = village["npc_position"]
	if pos.distance_to(npc_pos) < INTERACT_RANGE:
		return {"kind": "npc"}
	return {}

func _interact() -> void:
	var target: Dictionary = _nearest_interactable()
	if target.is_empty():
		return
	match target["kind"]:
		"pickup":
			if delivery_manager.pick_up_parcels():
				_show_message("Picked up 3 parcels! Deliver them to the cottages.")
		"deliver":
			var cottage_id: String = target["id"]
			if delivery_manager.deliver(cottage_id):
				if delivery_manager.delivered_count() == 1:
					# The trust signal also sets a message, then this line runs
					# and would hide it. Say both things in the line the player keeps.
					_show_message("Delivered to %s! The garden gate is open." % cottage_id)
				else:
					_show_message("Delivered to %s!" % cottage_id)
		"npc":
			_show_message("Mabel: \"%s\"" % dialogue.next_line())

func _apply_season() -> void:
	var riverside: int = season_manager.get_route_state("riverside_path")
	var pond: int = season_manager.get_route_state("pond_crossing")
	var flood: Node3D = village["flood_water"]
	var flood_blocker: StaticBody3D = village["flood_blocker"]
	var ice: Node3D = village["ice"]
	var pond_blocker: StaticBody3D = village["pond_blocker"]
	flood.visible = riverside == SeasonManager.RouteState.BLOCKED
	# Solid when the route is blocked. The body itself has no on/off switch;
	# the collision shape does. Setting "disabled" on the body did nothing,
	# so the flood, the pond and the gate stayed solid after they "opened".
	_set_blocker_solid(flood_blocker, riverside == SeasonManager.RouteState.BLOCKED)
	ice.visible = pond == SeasonManager.RouteState.OPEN
	_set_blocker_solid(pond_blocker, pond != SeasonManager.RouteState.OPEN)
	# Delivery markers: hide a cottage's marker once its parcel is delivered.
	var markers: Dictionary = village["parcel_markers"]
	for cottage_id in markers.keys():
		(markers[cottage_id] as Node3D).visible = not bool(delivery_manager.delivered.get(cottage_id, false))
	var pickup_marker: Node3D = village["pickup_marker"]
	pickup_marker.visible = delivery_manager.can_pick_up()
	# Garden gate opens with trust.
	var gate: Node3D = village["garden_gate"]
	var gate_blocker: StaticBody3D = village["garden_blocker"]
	gate.visible = not delivery_manager.garden_shortcut_open
	_set_blocker_solid(gate_blocker, not delivery_manager.garden_shortcut_open)

func _on_season_changed(_new_season: int) -> void:
	_apply_season()

func _on_parcels_picked_up(count: int) -> void:
	_apply_season()

func _on_parcel_delivered(_cottage_id: String, _delivered: int, _total: int) -> void:
	_apply_season()

func _on_all_delivered() -> void:
	_show_message("Round complete! All 3 parcels delivered. Day %d done — press N to pass time." % day_cycle.day)

func _on_trust_unlocked() -> void:
	_apply_season()
	_show_message("Mabel trusts you now — the garden gate is open!")

func _on_bell() -> void:
	_show_message("Ding ding! 🔔")

# --- Save / load -------------------------------------------------------------

func save_game() -> bool:
	var state: Dictionary = {
		"day": day_cycle.day,
		"time_of_day": day_cycle.time_of_day,
		"season": season_manager.current_season,
		"delivery": delivery_manager.state_dict(),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not open save file for writing.")
		return false
	file.store_string(JSON.stringify(state))
	file.close()
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		_show_message("No save file yet — press F5 to save first.")
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Could not open save file for reading.")
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Save file is not a valid dictionary.")
		return false
	var state: Dictionary = parsed
	day_cycle.day = int(state.get("day", 1))
	day_cycle.time_of_day = float(state.get("time_of_day", 8.0))
	delivery_manager.load_state_dict(state.get("delivery", {}))
	season_manager.set_season(int(state.get("season", 0)))
	_apply_season()
	return true

# --- Headless autotest -------------------------------------------------------
# Scripted check of the whole slice: seasons table, pickup, 3 deliveries,
# trust unlock, save/load. Prints AUTOTEST PASS / AUTOTEST FAIL and quits.

func _autotest_tick() -> void:
	# quit() doesn't stop the function immediately. Never keep going after a fail,
	# or a later check could still print AUTOTEST PASS.
	if _autotest_failed:
		return
	# Riding checks run after the loop above. They need every frame, not the
	# 5-frame step used by the teleport checks.
	if _autotest_step >= 8:
		_autotest_feel()
		return
	_autotest_wait += 1
	if _autotest_wait < 5:
		return
	_autotest_wait = 0
	match _autotest_step:
		0:
			_autotest_check(season_manager.current_season == SeasonManager.Season.SPRING, "starts in spring")
			_autotest_check(season_manager.get_route_state("riverside_path") == SeasonManager.RouteState.BLOCKED, "spring riverside flooded/blocked")
			_autotest_check(season_manager.get_route_state("pond_crossing") == SeasonManager.RouteState.BLOCKED, "pond blocked outside winter")
			_autotest_check(season_manager.get_route_state("hill_path") == SeasonManager.RouteState.OPEN, "hill open in spring")
			_autotest_check(_blocker_is_solid(village["flood_blocker"]), "spring flood wall actually blocks the path")
			_autotest_check(_blocker_is_solid(village["pond_blocker"]), "pond wall actually blocks the crossing")
		1:
			_teleport_bike(village["pickup_point"])
			_autotest_check(delivery_manager.pick_up_parcels(), "pickup at post office")
			_autotest_check(delivery_manager.parcels_in_satchel == 3, "satchel holds 3 parcels")
		2:
			_teleport_bike((village["delivery_points"] as Dictionary)["cottage_a"])
			_autotest_check(delivery_manager.deliver("cottage_a"), "deliver cottage A")
			_autotest_check(delivery_manager.trust == 1, "trust is 1 after first delivery")
			_autotest_check(delivery_manager.garden_shortcut_open, "garden shortcut unlocked by trust")
		3:
			# A frame has passed since cottage A, so the gate shape has updated.
			_autotest_check(not _blocker_is_solid(village["garden_blocker"]), "garden gate opens as soon as trust is earned")
			_teleport_bike((village["delivery_points"] as Dictionary)["cottage_b"])
			_autotest_check(delivery_manager.deliver("cottage_b"), "deliver cottage B")
		4:
			_teleport_bike((village["delivery_points"] as Dictionary)["cottage_c"])
			_autotest_check(delivery_manager.deliver("cottage_c"), "deliver cottage C")
			_autotest_check(delivery_manager.is_round_complete(), "round complete after 3 deliveries")
		5:
			season_manager.set_season(SeasonManager.Season.WINTER)
			_autotest_check(season_manager.get_route_state("pond_crossing") == SeasonManager.RouteState.OPEN, "winter pond frozen/open")
			_autotest_check(season_manager.get_route_state("hill_path") == SeasonManager.RouteState.SLOW, "winter hill icy/slow")
			_autotest_check(season_manager.get_route_state("riverside_path") == SeasonManager.RouteState.OPEN, "winter riverside open again")
		6:
			_autotest_check(not _blocker_is_solid(village["pond_blocker"]), "winter pond shortcut is physically open")
			_autotest_check(not _blocker_is_solid(village["flood_blocker"]), "winter riverside is physically open")
			_autotest_check(save_game(), "save game")
			delivery_manager.reset_round()
			season_manager.set_season(SeasonManager.Season.SPRING)
			_autotest_check(load_game(), "load game")
			_autotest_check(delivery_manager.delivered_count() == 3, "load restores 3 deliveries")
			_autotest_check(delivery_manager.trust == 3, "load restores trust (1 per delivery x3)")
			_autotest_check(season_manager.current_season == SeasonManager.Season.WINTER, "load restores winter")
		7:
			# Loop checks passed. Riding checks come next — don't quit yet.
			_autotest_step = 8
			_feel_state = 0
			return
	_autotest_step += 1

# Riding feel: top speed, camera, ground, steering, walls, the hill.
# Summer, because the save/load check above leaves the game in winter,
# and winter makes the hill icy. These checks are about the bike itself.
func _autotest_feel() -> void:
	match _feel_state:
		0:
			season_manager.set_season(SeasonManager.Season.SUMMER)
			_release_ride_actions()
			_teleport_bike(Vector3(40, 0.4, 40))
			bike.rotation = Vector3.ZERO
			bike.snap_camera_behind()
			_feel_frame = Engine.get_physics_frames()
			_feel_state = 1
		1:
			if not _feel_blockers_checked:
				_feel_blockers_checked = true
				_autotest_check(not _blocker_is_solid(village["garden_blocker"]), "garden shortcut is physically open after trust")
			if bike.is_on_floor():
				_release_ride_actions()
				bike.speed = 0.0
				bike.velocity = Vector3.ZERO
				Input.action_press("pedal_forward")
				_feel_frame = Engine.get_physics_frames()
				_feel_state = 2
			elif _phys_elapsed(_feel_frame) > 2.0:
				_autotest_check(false, "bike lands on the ground after spawn")
		2:
			var elapsed := _phys_elapsed(_feel_frame)
			if bike.speed >= bike.max_speed * 0.9:
				_autotest_check(elapsed <= 3.5, "bike reaches near top speed within 3.5s (took %.2fs)" % elapsed)
				_autotest_check(bike.camera_is_behind(0.7), "camera stays behind the bike while riding straight")
				var y: float = bike.global_position.y
				_autotest_check(bike.is_on_floor() and y > -0.25 and y < 2.5, "bike stays on the ground while riding (y=%.2f)" % y)
				_feel_yaw = bike.rotation.y
				Input.action_press("steer_right")
				_feel_frame = Engine.get_physics_frames()
				_feel_state = 3
			elif elapsed > 3.5:
				_autotest_check(false, "bike reaches near top speed within 3.5s (only %.1f m/s)" % bike.speed)
		3:
			if _phys_elapsed(_feel_frame) >= 1.0:
				var dyaw := absf(wrapf(bike.rotation.y - _feel_yaw, -PI, PI))
				_autotest_check(rad_to_deg(dyaw) > 40.0, "steering turns the bike at speed (%.0f degrees in 1s)" % rad_to_deg(dyaw))
				_autotest_check(bike.camera_is_behind(0.45), "camera stays behind the bike through a turn")
				Input.action_release("steer_right")
				Input.action_release("pedal_forward")
				_feel_state = 4
		4:
			_release_ride_actions()
			_teleport_bike(Vector3(0, 0.5, -12))
			bike.rotation = Vector3.ZERO  # face -Z, into the post office
			bike.speed = 0.0
			bike.velocity = Vector3.ZERO
			bike.snap_camera_behind()
			Input.action_press("pedal_forward")
			_feel_frame = Engine.get_physics_frames()
			_feel_state = 5
		5:
			if _phys_elapsed(_feel_frame) >= 2.0:
				var p := bike.global_position
				# The office front is at z=-14.5. Inside the building is further north.
				var stopped_outside := p.z > -14.7 and p.y > -0.25
				_autotest_check(stopped_outside, "bike stops at the post office instead of passing through (pos %s)" % p)
				# Stay on the throttle and turn. A door should not be a trap.
				Input.action_press("pedal_forward")
				Input.action_press("steer_right")
				_feel_frame = Engine.get_physics_frames()
				_feel_state = 9
		6:
			_release_ride_actions()
			_teleport_bike(Vector3(-18, 0.5, -16))
			bike.rotation = Vector3.ZERO  # face -Z, up the south face of the hill
			bike.speed = 0.0
			bike.velocity = Vector3.ZERO
			bike.snap_camera_behind()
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
				if not _autotest_failed:
					print("AUTOTEST PASS — vertical slice loop verified")
					get_tree().quit(0)
				_feel_state = 8
		9:
			if _phys_elapsed(_feel_frame) >= 1.5:
				var slid: bool = absf(bike.global_position.x) > 0.6 and bike.global_position.y > -0.25
				_autotest_check(slid, "bike can steer off a wall it is pressed against (pos %s)" % bike.global_position)
				_release_ride_actions()
				_feel_state = 6

func _phys_elapsed(start_frame: int) -> float:
	return float(Engine.get_physics_frames() - start_frame) / float(Engine.physics_ticks_per_second)

func _release_ride_actions() -> void:
	Input.action_release("pedal_forward")
	Input.action_release("pedal_back")
	Input.action_release("steer_left")
	Input.action_release("steer_right")
	Input.action_release("brake")

func _autotest_check(ok: bool, what: String) -> void:
	if ok:
		print("AUTOTEST OK: ", what)
	else:
		print("AUTOTEST FAIL: ", what)
		_autotest_failed = true
		get_tree().quit(1)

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
	bike.global_position = pos + Vector3(0, 0.3, 0)
	bike.velocity = Vector3.ZERO
	bike.speed = 0.0
	bike.snap_camera_behind()
