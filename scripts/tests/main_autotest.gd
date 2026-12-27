# Headless autotest driver (MUD-178 split from main.gd). `g` is the
# Main node (weak ref); checks drive the real game flow.
extends RefCounted

const SaveSystemScript = preload("res://scripts/save_system.gd")
const SeasonManagerScript = preload("res://scripts/season_manager.gd")
const RequestManagerScript = preload("res://scripts/request_manager.gd")
const SortingGameScript = preload("res://scripts/sorting_game.gd")
const VillagerScheduleScript = preload("res://scripts/villager_schedule.gd")

# Mirrors Main.GameState (kept in sync; MUD-197 owns the real enum).
const GameState = {"TITLE": 0, "PLAYING": 1, "PAUSED": 2, "SUMMARY": 3, "CUTSCENE": 4, "ENDING": 5, "FREE_ROAM": 6}

var _g_ref: WeakRef
var g:
	get:
		return _g_ref.get_ref()


func _init(game: Node) -> void:
	_g_ref = weakref(game)


func _autotest_tick() -> void:
	if g._autotest_failed:
		return
	if g._autotest_step >= 12:
		_autotest_feel()
		return
	g._autotest_wait += 1
	if g._autotest_wait < 5:
		return
	g._autotest_wait = 0
	var targets: Array = g.delivery_manager.todays_targets
	match g._autotest_step:
		0:
			_autotest_check(g.state == GameState.TITLE, "game starts on the title screen")
			_autotest_check(not g.bike.controls_enabled, "bike is parked on the title screen")
			var title_scroll := g._title_panel.get_node_or_null("TitleScroll") as ScrollContainer
			_autotest_check(title_scroll != null and title_scroll.follow_focus,
				"tall title card can scroll to focused controls")
			# Reuse the title's actual controls text and font with the expanded locale.
			var title_hint := g._title_panel.find_child("TitleControlsHint", true, false) as Label
			if title_hint:
				var prior_text := title_hint.text
				var prior_locale := TranslationServer.get_locale()
				var prior_scale: float = g.text_scale
				TranslationServer.set_locale("qps")
				title_hint.text = tr(prior_text)
				g.text_scale = 1.5
				g._ui.apply_text_scale()
				var font := title_hint.get_theme_font("font")
				var font_size := title_hint.get_theme_font_size("font_size")
				var natural_width := 0.0
				for line in title_hint.text.split("\n"):
					natural_width = maxf(natural_width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
				_autotest_check(natural_width > g.get_viewport().get_visible_rect().size.x
					and title_hint.get_combined_minimum_size().x == 760.0
					and title_hint.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART,
					"expanded title controls wrap instead of widening the card")
				TranslationServer.set_locale(prior_locale)
				title_hint.text = prior_text
				g.text_scale = prior_scale
				g._ui.apply_text_scale()
			else:
				_autotest_check(false, "the title controls hint exists")
			g.start_game()
			_autotest_check(g.state == GameState.PLAYING and g.bike.controls_enabled,
				"starting the game enables riding")
			g._update_hud()
			_autotest_check(g._hint_label.text == g.tutorial_hint()
				and g._hint_label.text.contains("Tutorial:"),
				"day 1 shows the first-round tutorial hint in the HUD")
			g.sorting_done_today = false
			g._maybe_open_sorting()
			_autotest_check(not g._sorting_panel.visible,
				"day 1 starts without the sorting panel blocking the first ride")
			g.sorting_done_today = true
			_autotest_check(g.season_manager.current_season == g.SeasonManagerScript.Season.SPRING,
				"starts in spring")
			_autotest_check(g.season_manager.get_route_state("riverside_path") == g.SeasonManagerScript.RouteState.BLOCKED,
				"spring riverside flooded/blocked")
			_autotest_check(g._blocker_is_solid(g.village["flood_blocker"]), "flood wall blocks the path")
			_autotest_check(g._blocker_is_solid(g.village["pond_blocker"]), "pond wall blocks the crossing")
			_autotest_check(targets.size() == 3, "three delivery targets today")
			_autotest_check(g.objective()["text"].contains("Pick up"), "objective points at pickup")
			# Colour-blind safe markers (#264): shape + label, not colour alone.
			var pickup_marker = g.village["pickup_marker"]
			var delivery_marker = g.village["parcel_markers"][targets[0]]
			_autotest_check(pickup_marker.get_meta("marker_kind") == "pickup"
				and pickup_marker.get_meta("marker_shape") == "diamond"
				and pickup_marker.get_meta("beacon_shape") == "round",
				"pickup marker is a diamond with a round beacon")
			_autotest_check(delivery_marker.get_meta("marker_kind") == "deliver"
				and delivery_marker.get_meta("marker_shape") == "pin"
				and delivery_marker.get_meta("beacon_shape") == "square",
				"delivery marker is a pin with a square beacon")
			_autotest_check((pickup_marker.get_meta("marker_label") as Label3D).text.contains("PICK UP")
				and (delivery_marker.get_meta("marker_label") as Label3D).text.contains("DELIVER"),
				"markers carry distinct text labels")
			_autotest_check(g.objective()["kind"] == "pickup"
				and g.objective()["text"].begins_with("◆"),
				"objective glyph matches the pickup marker shape")
			_autotest_check(int(g.village.get("static_batch_count", 0)) > 0
				and int(g.village.get("static_batch_instances", 0)) > 100,
				"static village meshes are batched into MultiMeshes")
			# #286: slow-changing sky and HUD text must not be rewritten every frame.
			var sky_before: int = g._world.sky_update_count
			g._world._update_sky_and_lamps(1.0 / 60.0)
			var sky_primed: int = g._world.sky_update_count
			for _i in 120:
				g._world._update_sky_and_lamps(1.0 / 60.0)
			_autotest_check(g._world.sky_update_count == sky_primed and sky_primed - sky_before <= 1,
				"sky and environment are not re-applied while the clock barely moves")
			g.day_cycle.advance_hours(0.02)
			g._world._update_sky_and_lamps(1.0 / 60.0)
			_autotest_check(g._world.sky_update_count == sky_primed + 1,
				"sky and environment refresh once the clock has moved on")
			g.day_cycle.time_of_day -= 0.02
			g._ui._update_hud()
			var hud_before: int = g._ui.hud_refresh_count
			for _i in 60:
				g._ui._update_hud_throttled(1.0 / 60.0)
			_autotest_check(g._ui.hud_refresh_count - hud_before <= 11,
				"HUD text refreshes about ten times a second, not every frame")
			_autotest_check(g.audio._streams.has("music") and g.audio._streams.has("bell"),
				"synthesised music and bell exist")
			for bus_name in ["Master", "Music", "SFX", "Ambience", "UI", "Voice"]:
				_autotest_check(AudioServer.get_bus_index(bus_name) >= 0,
					"audio bus exists: " + bus_name)
			g.audio.set_bus_volume("Music", 0.5)
			_autotest_check(absf(g.audio.get_bus_volume("Music") - 0.5) < 0.01
				and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
					- linear_to_db(0.5)) < 0.1, "per-bus volume applies to Music bus")
			g.audio.set_bus_volume("Music", 0.55)
		1:
			g._teleport_bike(g.village["pickup_point"])
			g._interact()
			_autotest_check(g.delivery_manager.parcels_in_satchel == 3, "pickup via interact gives 3 parcels")
			_autotest_check(g.objective()["text"].contains("Deliver") and g.objective()["text"].contains("to "), "objective switches to delivery")
			_autotest_check(g.objective()["kind"] == "deliver"
				and g.objective()["text"].begins_with("▼")
				and g.village["parcel_markers"][targets[0]].visible
				and (g.village["parcel_markers"][targets[0]].get_meta("marker_label") as Label3D).text.contains("DELIVER"),
				"delivery objective glyph and marker label agree")
		2:
			g._teleport_bike(g.village["delivery_points"][targets[0]])
			g._interact()
			_autotest_check(g.delivery_manager.delivered_count() == 1, "first delivery via interact")
			_autotest_check(g.delivery_fx_count >= 1, "delivery parcel toss starts")
			var parcel := g.get_node_or_null("DeliveryParcel") as MeshInstance3D
			_autotest_check(parcel != null and parcel.global_position.is_equal_approx(
				g.bike.global_position + Vector3(0, 1.15, 0)), "delivery parcel starts at the basket in world space")
			# Ensure world placement does not depend on the parent's transform.
			# Restore the temporary translation synchronously before physics/tweens run.
			var original_position: Vector3 = g.position
			g.position += Vector3(5, 3, -7)
			var expected_pop: Vector3 = g.village["delivery_points"][targets[0]] + Vector3(0, 1.1, 0)
			g._spawn_delivery_pop(expected_pop)
			var pop := g.get_node_or_null("DeliveryPop") as CPUParticles3D
			var pop_at_door := pop != null and pop.global_position.is_equal_approx(expected_pop)
			if pop != null:
				pop.queue_free()
			g.position = original_position
			_autotest_check(pop_at_door, "delivery pop uses the door's world position under a translated parent")
			_autotest_check(g.bike.controls_enabled, "delivery does not freeze the player")
			_autotest_check(g.delivery_manager.garden_shortcut_open, "garden shortcut unlocked by trust")
		3:
			_autotest_check(not g._blocker_is_solid(g.village["garden_blocker"]),
				"garden gate collider opens with trust")
			g._teleport_bike(g.village["delivery_points"][targets[1]])
			g._interact()
			_autotest_check(g.delivery_manager.delivered_count() == 2, "second delivery")
		4:
			g._teleport_bike(g.village["delivery_points"][targets[2]])
			g._interact()
			_autotest_check(g.delivery_manager.is_round_complete(), "round complete after 3 deliveries")
			_autotest_check(g.objective()["text"].contains("Return"), "objective sends you back")
			_autotest_check(g.objective()["kind"] == "return"
				and g.village["pickup_marker"].visible
				and (g.village["pickup_marker"].get_meta("marker_label") as Label3D).text.contains("RETURN"),
				"post-office marker label switches to RETURN")
		5:
			_autotest_check(g._gate_angle < -0.15, "garden gate visibly swings open")
			g._teleport_bike(g.village["pickup_point"])
			g._interact()
			_autotest_check(g.state == GameState.SUMMARY, "returning shows the day summary")
			g.start_next_day()
			_autotest_check(g.day_cycle.day == 2 and g.state == GameState.PLAYING, "next day starts")
			_autotest_check(g.delivery_manager.delivered_count() == 0
				and g.delivery_manager.todays_targets != targets, "new day, new targets")
			_autotest_check(g.delivery_manager.trust == 3 and g.delivery_manager.garden_shortcut_open,
				"trust and gate persist across days")
		6:
			# Dialogue with Mabel opens and closes cleanly.
			g._teleport_bike(g.village["npcs"]["mabel"]["position"] + Vector3(1.5, 0, 1.5))
			g._interact()
			_autotest_check(g._dialogue_open and not g.bike.controls_enabled and g.state == GameState.CUTSCENE, "chat opens in cutscene state and parks the bike")
			g._interact()
			_autotest_check(not g._dialogue_open and g.bike.controls_enabled and g.state == GameState.PLAYING, "chat closes back to playing and frees the bike")
			# #269: Hartley/Wren household reps have bodies and chat opens.
			for household in [["hartleys", "the Hartleys"], ["wrens", "the Wrens"]]:
				_autotest_check(g.village["npcs"].has(household[0]),
					"household NPC body exists: " + household[0])
				g._teleport_bike(g.village["npcs"][household[0]]["position"] + Vector3(1.5, 0, 1.5))
				g._interact()
				_autotest_check(g._dialogue_open and g._dialogue_name.text == household[1]
					and g._dialogue_text.text.length() > 10,
					"chat opens for " + household[1])
				g._interact()
				_autotest_check(not g._dialogue_open and g.state == GameState.PLAYING,
					"chat closes for " + household[1])
			# Exercise the clock with controlled elapsed time, independent of headless FPS.
			var clock_day: int = g.day_cycle.day
			var before: float = g._play_time_by_day.get(str(clock_day), 0.0)
			g._record_play_time(61.0)
			g.day_cycle.day = clock_day + 1
			var next_day_before: float = g._play_time_by_day.get(str(clock_day + 1), 0.0)
			g._record_play_time(12.0)
			_autotest_check(is_equal_approx(g._play_time_by_day[str(clock_day)], before + 61.0)
				and is_equal_approx(g._play_time_by_day[str(clock_day + 1)], next_day_before + 12.0),
				"active time is counted separately for each day")
			g.day_cycle.day = clock_day
			# Pause and resume.
			g._set_paused(true)
			_autotest_check(g.state == GameState.PAUSED, "pause opens")
			g._record_play_time(600.0)
			_autotest_check(is_equal_approx(g._play_time_by_day[str(clock_day)], before + 61.0),
				"paused time is not added to playtest timing")
			if OS.is_debug_build():
				_autotest_check(g._journal_label.text.contains(g.debug_play_time_summary())
					and g.debug_play_time_summary().contains("Day %d:" % (clock_day + 1)),
					"debug pause journal shows per-day timing")
			g._set_paused(false)
			_autotest_check(g.state == GameState.PLAYING, "pause resumes")
			# MUD-197: transition table refuses nonsense, allows story modes.
			_autotest_check(g.can_transition(GameState.CUTSCENE), "playing can enter a cutscene")
			_autotest_check(not g.can_transition(GameState.FREE_ROAM), "free roam only via the ending")
			_autotest_check(not g.set_state(GameState.FREE_ROAM) and g.state == GameState.PLAYING,
				"refused transition leaves the state alone")
			# Localisation (#71): pseudo-locale expands/accentuates UI text.
			TranslationServer.set_locale("qps")
			_autotest_check(tr("Start new game") != "Start new game"
				and tr("Start new game").begins_with("["),
				"pseudo-locale translates UI strings")
			TranslationServer.set_locale("en")
			_autotest_check(tr("Start new game") == "Start new game",
				"english locale restores UI strings")
			# Smart respawn: nearest recorded safe spot, not the post office.
			g._safe_spots.clear()
			g._safe_spots.append({"pos": Vector3(10, 0, 10), "yaw": 0.5})
			g._safe_spots.append({"pos": Vector3(-20, 0, -20), "yaw": -1.0})
			g._teleport_bike(Vector3(40, 0, 40))
			g._respawn()
			_autotest_check(g.bike.global_position.distance_to(Vector3(10, 0, 10)) < 2.0,
				"respawn returns to the nearest safe road spot")
			_autotest_check(absf(g.bike.rotation.y - 0.5) < 0.01,
				"respawn faces along the road")
		7:
			# Checked a step later: interpolation settles on the next
			# physics frame after the respawn teleport.
			var interp = g.bike.get_global_transform_interpolated().origin
			_autotest_check(Vector2(interp.x, interp.z).distance_to(
				Vector2(g.bike.global_position.x, g.bike.global_position.z)) < 0.5,
				"respawn teleport resets physics interpolation (no streak)")
			g.season_manager.set_season(g.SeasonManagerScript.Season.WINTER)
			_autotest_check(g.season_manager.get_route_state("pond_crossing") == g.SeasonManagerScript.RouteState.OPEN,
				"winter pond frozen/open")
			_autotest_check(g.season_manager.get_route_state("hill_path") == g.SeasonManagerScript.RouteState.SLOW,
				"winter hill icy/slow")
		8:
			_autotest_check(not g._blocker_is_solid(g.village["pond_blocker"]),
				"winter pond shortcut is physically open")
			_autotest_check((g.village["snow_caps"][0] as Node3D).visible, "snow caps show in winter")
			_autotest_check(not (g.village["flowers"][0] as Node3D).visible, "flowers hide in winter")
			_autotest_check((g.village["seasonal_particles"]["snow"] as Node3D).visible,
				"snowfall shows in winter")
			_autotest_check(not (g.village["grass"] as Node3D).visible, "grass tufts hide under snow")
			g._teleport_bike(Vector3(5, 0, 5))
			_autotest_check(g.save_game(), "save game")
		9:
			var saved_day: int = g.day_cycle.day
			g.delivery_manager.reset_game()
			g.season_manager.set_season(g.SeasonManagerScript.Season.SPRING)
			g._teleport_bike(Vector3(-30, 0, 30))
			var stored_timing: Dictionary = SaveSystemScript.read_slot(g.current_slot).get("game", {}).get("play_time_by_day", {})
			g._restore_play_time_by_day(null)
			_autotest_check(g._play_time_by_day.is_empty(), "missing timing in old saves defaults to empty")
			_autotest_check(g.load_game(), "load game")
			_autotest_check(not stored_timing.is_empty() and g._play_time_by_day == stored_timing,
				"slot reload restores the recorded playtest timing")
			_autotest_check(g.day_cycle.day == saved_day, "load restores the day")
			_autotest_check(g.delivery_manager.trust >= 3 and g.delivery_manager.trust_for("rose_cottage") >= 1, "load restores trust")
			_autotest_check(g.season_manager.current_season == g.SeasonManagerScript.Season.WINTER,
				"load restores winter")
			_autotest_check(g.bike.global_position.distance_to(Vector3(5, 0, 5)) < 1.5,
				"load restores bike position")
		10:
			g.season_manager.set_season(g.SeasonManagerScript.Season.AUTUMN)
			var foliage: Dictionary = g.village["foliage_materials"][0]
			var autumn_colour: Color = (foliage["material"] as StandardMaterial3D).albedo_color
			_autotest_check(autumn_colour.r > autumn_colour.g, "autumn foliage turns orange")
			g.season_manager.set_season(g.SeasonManagerScript.Season.SUMMER)
			_autotest_check((g.village["flowers"][0] as Node3D).visible, "flowers return in summer")
		11:
			# The F3 overlay is built only when OS.is_debug_build() is true
			# (editor and debug exports). CI runs the release Linux binary.
			if OS.is_debug_build():
				_autotest_check(g.bike.get("_overlay") != null,
					"F3 feel overlay exists in a debug build")
				_autotest_check(g.bike.call("toggle_feel_overlay") == true,
					"F3 overlay toggles on")
				g.bike.call("toggle_feel_overlay")
			_autotest_check(str(g.bike.call("feel_values_text")).contains("max_speed"),
				"copy-values text lists the feel numbers")
			g.season_manager.set_season(g.SeasonManagerScript.Season.SUMMER)
			_autotest_check(g.surface_at(Vector3(0, 0, 4)) == "road", "main street is road")
			_autotest_check(g.surface_at(Vector3(36, 0, -8)) == "path", "east lane is path")
			_autotest_check(g.surface_at(Vector3(-26, 0, -6)) == "gravel", "riverside is gravel")
			_autotest_check(g.surface_at(Vector3(20, 0, 30)) == "grass", "open field is grass")
			g.season_manager.set_season(g.SeasonManagerScript.Season.WINTER)
			_autotest_check(g.surface_at(Vector3(24, 0, -24)) == "ice", "frozen pond is ice")
			_autotest_check(g.surface_at(Vector3(20, 0, 30)) == "snow", "winter field is snow")
			g.season_manager.set_season(g.SeasonManagerScript.Season.SPRING)
			_autotest_check(g.surface_at(Vector3(-26, 0, 6)) == "mud", "spring flood margin is mud")
			g.season_manager.set_season(g.SeasonManagerScript.Season.SUMMER)
			# MUD-179: homes/residents/dialogue come from data files.
			_autotest_check(g.delivery_manager.HOME_IDS.size() >= 12
				and g.delivery_manager.HOME_IDS[0] == "rose_cottage",
				"resident data loads homes in order")
			_autotest_check(g.delivery_manager.home_name("rose_cottage") == "Rose Cottage"
				and g.delivery_manager.resident_name("hilltop_cottage") == "Old Tom",
				"home and resident names come from data")
			_autotest_check(g.dialogue.person_name("mabel") == "Mabel"
				and g.dialogue.next_line("priya", false).length() > 10,
				"dialogue lines come from data")
			_autotest_check(FileAccess.file_exists("res://data/residents/rose_cottage.json"),
				"resident data file exists on disk")
			# MUD-180: save v3 slots, v2 migration, future-version refusal.
			var migrated: Dictionary = g.SaveSystemScript.migrate(
				{"version": 2, "day": 4, "season": 1, "delivery": {}})
			_autotest_check(migrated.get("ok", false) and migrated.get("migrated", false)
				and int(migrated["game"]["day"]) == 4, "v2 save migrates into slot 1 shape")
			var future: Dictionary = g.SaveSystemScript.migrate({"version": 99, "game": {}})
			_autotest_check(not future.get("ok", true)
				and str(future.get("error", "")).contains("newer version"),
				"future save version refused with a friendly message")
			_autotest_check(g.save_game(2), "save to slot 2")
			var meta2: Dictionary = g.SaveSystemScript.slot_metadata(2)
			_autotest_check(int(meta2.get("day", 0)) == g.day_cycle.day
				and meta2.has("season") and meta2.has("play_time") and meta2.has("timestamp"),
				"slot metadata has day, season, play time, timestamp")
			_autotest_check(g.load_game(2) and g.current_slot == 2, "load from slot 2")
			# MUD-181: fault scenarios use a separate scratch directory, not these slots.
			for check in preload("res://tools/save_recovery_test.gd").run():
				_autotest_check(check["ok"], check["words"])
			g.current_slot = 1
			# MUD-182: autosave points + icon.
			_autotest_check(g.autosave_count >= 3 and g.last_autosave_reason in g.AUTOSAVE_POINTS,
				"autosaved at day start / delivery / summary (%d times)" % g.autosave_count)
			_autotest_check(g.autosave("delivery") and g._autosave_label.visible,
				"autosave icon shows during the save")
			# MUD-184: the 7-day week (MUD-183 example mapping).
			_autotest_check(g.day_cycle.day_name(1) == "Monday"
				and g.day_cycle.day_name(7) == "Sunday"
				and g.day_cycle.is_final_day(7) and not g.day_cycle.is_final_day(6)
				and g.day_cycle.days_left(5) == 2,
				"week calendar: Monday to Sunday, final day, days left")
			_autotest_check(g.day_cycle.calendar_text().contains("of 7"),
				"HUD calendar text shows day of 7")
			# MUD-185: season schedule tied to the story week.
			var schedule_ok = true
			var expected = [0, 0, 1, 1, 2, 2, 3]
			for d in range(1, 8):
				if g.season_manager.season_for_day(d) != expected[d - 1]:
					schedule_ok = false
			_autotest_check(schedule_ok,
				"season schedule Spring1-2 Summer3-4 Autumn5-6 Winter7")
			g.season_manager.set_season(0)
			_autotest_check(g.season_manager.apply_schedule_for_day(3)
				and g.season_manager.current_season == 1
				and not g.season_manager.apply_schedule_for_day(4),
				"season turns overnight only on schedule days")
			# MUD-186: mail types.
			_autotest_check(g.delivery_manager.MAIL_TYPES.size() >= 5
				and g.delivery_manager.mail_types_today().size() >= 3,
				"at least 3 mail types used in today's round")
			var saved_mail: Dictionary = g.delivery_manager.todays_mail.duplicate()
			g.delivery_manager.todays_mail[g.delivery_manager.todays_targets[0]] = "bulky"
			g.delivery_manager.picked_up_today = true
			g.delivery_manager.delivered[g.delivery_manager.todays_targets[0]] = false
			_autotest_check(g.delivery_manager.mail_speed_multiplier() < 1.0
				and g.delivery_manager.satchel_summary().contains("Bulky"),
				"bulky mail slows the bike and shows in the satchel")
			g.delivery_manager.todays_mail = saved_mail
			# MUD-187: sorting mini-game logic + panel auto-sort/skip.
			var sg: RefCounted = g.SortingGameScript.new()
			sg.setup(g.delivery_manager.todays_targets, g.delivery_manager.todays_mail)
			var first_home: String = g.delivery_manager.todays_targets[0]
			_autotest_check(not sg.sort_item(first_home, g.delivery_manager.todays_targets[1])
				and sg.sort_item(first_home, first_home) and not sg.is_complete(),
				"sorting: wrong pigeonhole is gentle, right one sorts")
			sg.auto_sort()
			_autotest_check(sg.is_complete(), "sorting: auto-sort completes the round prep")
			g._open_sorting()
			g._sorting.skip()
			g._close_sorting()
			_autotest_check(g.sorting_done_today and not g._sorting_panel.visible,
				"sorting: skip closes panel and feeds the round")
			# MUD-188: round generator v2.
			_autotest_check(g.delivery_manager.round_size_for_day(1) == 3
				and g.delivery_manager.round_size_for_day(7) == mini(6, g.delivery_manager.HOME_IDS.size())
				and g.delivery_manager.estimated_round_minutes(1) >= 8,
				"round ramp grows gently over the week")
			_autotest_check(g.delivery_manager.targets_for_day(4) == g.delivery_manager.targets_for_day(4)
				and g.delivery_manager.targets_for_day(7).has("rose_cottage")
				and g.delivery_manager.targets_for_day(4).has("orchard_cottage"),
				"rounds deterministic per day, story deliveries always included")
			# MUD-189: per-resident trust.
			var before: int = g.delivery_manager.trust_for("rose_cottage")
			g.delivery_manager.gain_trust("rose_cottage", 1, "quest")
			g.delivery_manager.chatted_today.clear()
			var chat_level: int = g.delivery_manager.gain_trust("rose_cottage", 1, "chat")
			var chat_again: int = g.delivery_manager.gain_trust("rose_cottage", 1, "chat")
			_autotest_check(chat_level == before + 2 and chat_again == chat_level
				and g.delivery_manager.trust_hearts("rose_cottage").contains("♥")
				and g.delivery_manager.journal_text().contains("Mabel"),
				"per-resident trust: quest+chat gains, chat once a day, hearts/journal")
			_autotest_check(g.delivery_manager.state_dict().has("trust_by_home"),
				"per-resident trust is saved")
			# MUD-190: trust unlocks table.
			_autotest_check(g.delivery_manager.UNLOCKS.size() >= 4
				and g.delivery_manager.has_unlock("garden_gate")
				and g.delivery_manager.garden_shortcut_open,
				"unlock table has 4+ entries, garden gate migrated")
			g.delivery_manager.gain_trust("pond_cottage", 1, "quest")
			_autotest_check(g.delivery_manager.has_unlock("pond_bench")
				and g.delivery_manager.journal_text().contains("★"),
				"trust level unlocks wired effects, shown in journal")
			# MUD-191: requests with deliver/visit/find steps.
			_autotest_check(g.requests.REQUESTS.size() >= 3,
				"request data has 3+ favours")
			var rm: Node = g.RequestManagerScript.new()
			g.add_child(rm)
			rm.start("tom_lost_scarf")
			rm.handle_event({"type": "find", "place": "green"})
			var finished: Array = rm.handle_event({"type": "visit", "person_id": "tom"})
			_autotest_check(finished.has("tom_lost_scarf")
				and rm.state_dict()["completed"].has("tom_lost_scarf"),
				"request steps advance and complete, saved in state")
			rm.queue_free()
			# MUD-192: interaction priorities, facing, named prompts.
			var pos = Vector3.ZERO
			var cands: Array = [
				{"kind": "npc", "id": "mabel", "position": Vector3(0, 0, -1), "prompt": "chat"},
				{"kind": "deliver", "id": "rose_cottage", "position": Vector3(0, 0, -3), "prompt": "deliver"},
				{"kind": "inspect", "id": "brook_cottage", "position": Vector3(0, 0, -0.5), "prompt": "inspect"}]
			_autotest_check(g.choose_interactable(cands, pos, Vector3(0, 0, -1))["kind"] == "deliver",
				"interaction priority: deliver beats talk and inspect")
			var far_cands: Array = [
				{"kind": "deliver", "id": "rose_cottage", "position": Vector3(0, 0, -3), "prompt": "deliver"}]
			_autotest_check(g.choose_interactable(far_cands, pos, Vector3(0, 0, 1)).is_empty(),
				"interaction facing: targets behind you are skipped at range")
			_autotest_check(g.prompt_glyph() in ["E", "Ⓐ"],
				"controller prompt glyph hook present")
			# MUD-193: villager schedules.
			_autotest_check(g.VillagerScheduleScript.place_for("tom", 9.0) == "fields"
				and g.VillagerScheduleScript.place_for("tom", 12.5) == "green"
				and g.VillagerScheduleScript.place_for("priya", 9.0) == "shop",
				"schedule data: Tom fields->green, Priya at the shop")
			_autotest_check(g.VillagerScheduleScript.position_for("mabel", 9.0, Vector3.ZERO)
				.distance_to(g.VillagerScheduleScript.position_for("mabel", 15.0, Vector3.ZERO)) > 3.0
				and g.villager_place("mabel") != "",
				"scheduled positions move; dialogue/quests can check location")
			# MUD-194: lost stamps collectibles.
			_autotest_check(g.collectibles.total() >= 20 and g.collectibles.total() <= 30
				and g.collectibles.season_route_count() >= 3,
				"24 lost stamps, some only on season routes")
			var found_before: int = g.collectibles.found()
			g.collectibles.collect("village_green")
			_autotest_check(g.collectibles.found() == found_before + 1
				and g.collectibles.album_text().contains("Stamp album")
				and g.collectibles.state_dict()["collected"].has("village_green"),
				"stamp collects, fills album, and is saved")
			# MUD-195: bike cosmetics unlocked by trust.
			_autotest_check(g.cosmetics.COSMETICS.size() >= 6,
				"at least 6 bike cosmetics in data")
			var locked: Array = g.cosmetics.unlocked_of_kind("paint", {})
			var unlocked_paints: Array = g.cosmetics.unlocked_of_kind("paint",
				{"rose_cottage": 2, "pond_cottage": 2})
			var cycled: Dictionary = g.cosmetics.cycle("paint",
				{"rose_cottage": 2, "pond_cottage": 2})
			g._apply_cosmetics()
			_autotest_check(locked.size() == 1 and unlocked_paints.size() == 3
				and not cycled.is_empty()
				and g.bike.call("cosmetic_colour", "paint") != Color(0.78, 0.22, 0.2),
				"trust unlocks paints; menu cycle recolours the bike")
			_autotest_check(g.cosmetics.state_dict()["selected"].has("paint"),
				"selected cosmetics are saved")
			# MUD-202: art direction sheet with our own screenshots.
			_autotest_check(_repo_or_pack_file_exists("res://docs/art-direction.md")
				and _repo_or_pack_file_exists("res://docs/images/winter-pond.jpg"),
				"art direction sheet and season screenshots exist")
			# MUD-204: layout readability and routes.
			_autotest_check(g.village["route_signs"].size() >= 4
				and g.village["flood_markers"] == 3,
				"season routes signposted with flood markers")
			_autotest_check(g.village["reserved_plots"].size() + g.delivery_manager.HOME_IDS.size() >= 12
				and _repo_or_pack_file_exists("res://docs/images/village-layout.jpg"),
				"reserved plots give room for 12-15 homes, layout image in docs")
			# Ray from the post office door into the building must be blocked;
			# a ray across the open green must be clear.
			var blocked = float(g.bike.call("camera_clearance_frac",
				Vector3(0, 1.45, -11), Vector3(0, 2.3, -20)))
			_autotest_check(blocked < 0.9,
				"camera clearance sees the post office wall (frac %.2f)" % blocked)
			var clear = float(g.bike.call("camera_clearance_frac",
				Vector3(0, 1.45, 2), Vector3(0, 2.3, 9)))
			_autotest_check(clear > 0.9,
				"camera clearance is clear across the green (frac %.2f)" % clear)
			g.bike.call("apply_camera_look", Vector2(200, 0))
			_autotest_check(absf(float(g.bike.get("_cam_orbit_yaw"))) > 0.5,
				"mouse look orbits the camera")
			g.bike.call("apply_camera_look", Vector2(0, 10000))
			_autotest_check(float(g.bike.get("_cam_orbit_pitch")) <= 0.65,
				"camera pitch is clamped above ground")
			g.bike.set("_cam_idle", 99.0)
			var head_on: Dictionary = g.bike.call("collision_response", 1.0, 12.0)
			_autotest_check(float(head_on["bounce"]) > 0.5 and float(head_on["bounce"]) <= 2.2,
				"head-on hit bounces back a little, capped (%.2f)" % float(head_on["bounce"]))
			var glance: Dictionary = g.bike.call("collision_response", 0.1, 12.0)
			_autotest_check(float(glance["kept_fraction"]) > 0.85,
				"glancing hit keeps most speed")
			_autotest_check((g.village["bump_spots"] as Array).size() == 3,
				"three gentle bump spots in the village")
			g.bike.call("launch_hop", 2.4)
			_autotest_check(g.bike.velocity.y > 1.0, "bump hop gives air time")
			g.bike.call("_land")
			_autotest_check(float(g.bike.get("_squash")) > 0.9,
				"landing squash triggers")
			g.bike.velocity = Vector3.ZERO
			for action in ["pedal_forward", "pedal_back", "steer_left", "steer_right",
					"brake", "interact", "bell", "pause_game", "respawn", "mute"]:
				_autotest_check(g.action_has_joypad(action),
					"controller binding exists for %s" % action)
			_autotest_check(float(g.bike.call("shape_analogue", 0.1)) == 0.0,
				"stick deadzone ignores drift")
			var half = float(g.bike.call("shape_analogue", 0.575))
			_autotest_check(half > 0.3 and half < 0.65,
				"half stick tilt steers gently (%.2f)" % half)
			_autotest_check(absf(float(g.bike.call("shape_analogue", 1.0)) - 1.0) < 0.01,
				"full stick tilt gives full lock")
			_autotest_check(float(g.bike.call("shape_analogue", -1.0)) < -0.99,
				"analogue shaping is symmetric")
			g.bike.set("_downhill_factor", 0.0)
			_autotest_check(absf(float(g.bike.call("downhill_cap")) - g.bike.max_speed) < 0.01,
				"flat cap is normal top speed")
			g.bike.set("_downhill_factor", 1.0)
			_autotest_check(float(g.bike.call("downhill_cap")) > g.bike.max_speed + 3.0,
				"downhill cap exceeds top speed by a capped bonus")
			g.bike.set("_downhill_factor", 0.0)
			_autotest_check(g.audio._streams.has("tick"), "freewheel tick sound exists")
			g.bike.set("speed", 0.0)
			_autotest_check(float(g.bike.call("speed_wind_amount")) == 0.0,
				"no wind effect at village speed")
			g.bike.set("speed", float(g.bike.get("max_speed")))
			_autotest_check(float(g.bike.call("speed_wind_amount")) > 0.95,
				"wind effect full at top speed")
			g.bike.set("speed", 0.0)
			_autotest_check(g.audio._streams.has("wind"), "synthesised wind loop exists")
			g.audio.call("set_wind", 0.5)
			_autotest_check(absf(float(g.audio.get("wind_amount")) - 0.5) < 0.01,
				"wind volume follows the speed amount")
			g.audio.call("set_wind", 0.0)
			_autotest_check(float(g.village["hill_radius"]) > 15.0,
				"icy hill zone covers the ramp corners (radius %.1f)" % float(g.village["hill_radius"]))
			_autotest_check(g.bike.find_children("TyreMark", "", true, false).size() == 2,
				"both tyres carry a pale spin mark")
			# #263/#265/#266: accessibility settings persist + wire up.
			var read_settings = func() -> Dictionary:
				var f := FileAccess.open("user://settings.json", FileAccess.READ)
				if f == null:
					return {}
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				f.close()
				return parsed if typeof(parsed) == TYPE_DICTIONARY else {}
			g.set_reduce_motion(true)
			g.bike.set("speed", float(g.bike.get("max_speed")))
			g.bike.call("_apply_camera_pose", 1.0)
			_autotest_check(g.bike.reduce_motion
				and absf(g.bike._camera.fov - g.bike.camera_fov) < 0.01
				and bool(read_settings.call().get("reduce_motion", false)),
				"reduce motion: bike hook set, FOV stays calm at speed, persisted")
			g.set_reduce_motion(false)
			g.bike.set("speed", 0.0)
			g.bike.call("snap_camera_behind")
			g.set_text_scale(1.5)
			_autotest_check(g._status_label.get_theme_font_size("font_size") == 26
				and g._dialogue_text.get_theme_font_size("font_size") == 36
				and absf(float(read_settings.call().get("text_scale", 0.0)) - 1.5) < 0.01,
				"text size 150% scales HUD and dialogue fonts, persisted")
			g.set_text_scale(1.0)
			_autotest_check(g._status_label.get_theme_font_size("font_size") == 17,
				"text size back to 100% restores HUD font")
			g.set_captions(true)
			g.audio.play("bell")
			_autotest_check(g._caption_label.visible
				and g._caption_label.text.contains("bell")
				and bool(read_settings.call().get("captions", false)),
				"captions on: bell cue shows [bell rings], persisted")
			g.audio.play("deliver")
			_autotest_check(g._caption_label.text.contains("delivered"),
				"captions on: delivery cue shows [parcel delivered]")
			g.set_captions(false)
			g._caption_label.text = ""
			g.audio.play("bell")
			_autotest_check(not g._caption_label.visible and g._caption_label.text == "",
				"captions off: no caption appears")
			g.rebind_action("bell", KEY_H)
			var bell_keys: Array = []
			for ev in InputMap.action_get_events("bell"):
				if ev is InputEventKey:
					bell_keys.append(ev.physical_keycode)
			var saved_bell: Array = read_settings.call().get("key_bindings", {}).get("bell", [])
			_autotest_check(bell_keys == [KEY_H] and g.action_has_joypad("bell")
				and saved_bell.size() == 1 and int(saved_bell[0]) == KEY_H,
				"rebind bell to H: InputMap updated, controller kept, persisted")
			# Simulate a restart: reload settings and confirm the binding.
			g._load_accessibility_settings()
			bell_keys.clear()
			for ev in InputMap.action_get_events("bell"):
				if ev is InputEventKey:
					bell_keys.append(ev.physical_keycode)
			_autotest_check(bell_keys == [KEY_H] and g.binding_text("bell") == "H",
				"rebind survives a settings reload (restart round-trip)")
			g.reset_key_bindings()
			_autotest_check(g.binding_text("bell") == "B"
				and g.binding_text("pedal_forward").contains("W"),
				"reset controls restores the defaults")
			# #330: Low/Medium/High presets apply live and persist.
			g.season_manager.set_season(g.SeasonManagerScript.Season.SUMMER)
			g.set_quality("Low")
			_autotest_check(g.current_quality == "Low"
				and g.get_viewport().msaa_3d == Viewport.MSAA_DISABLED
				and absf(g.get_viewport().scaling_3d_scale - 0.75) < 0.01
				and not g.environment.glow_enabled
				and not (g.village["grass"] as Node3D).visible
				and absf(g.sun.directional_shadow_max_distance - 70.0) < 0.01
				and (g.village["seasonal_particles"]["snow"]
					as CPUParticles3D).amount == 84
				and str(read_settings.call().get("graphics_quality", "")) == "Low"
				and g._quality_button.text.contains("Low"),
				"Low preset: 0.75 render scale, no glow/grass, 35% particles, persisted")
			g.season_manager.set_season(g.SeasonManagerScript.Season.SPRING)
			_autotest_check(not (g.village["grass"] as Node3D).visible,
				"season change does not resurrect grass on Low")
			g.season_manager.set_season(g.SeasonManagerScript.Season.SUMMER)
			# Simulate a restart: reload settings, re-apply as _ready does.
			g.current_quality = "High"
			g._load_accessibility_settings()
			g.apply_quality(g.current_quality)
			_autotest_check(g.current_quality == "Low"
				and not g.environment.glow_enabled,
				"quality survives a settings reload (restart round-trip)")
			g.set_quality("High")
			_autotest_check(g.get_viewport().msaa_3d == Viewport.MSAA_4X
				and absf(g.get_viewport().scaling_3d_scale - 1.0) < 0.01
				and g.environment.glow_enabled
				and (g.village["grass"] as Node3D).visible
				and (g.village["seasonal_particles"]["snow"]
					as CPUParticles3D).amount == 240
				and str(read_settings.call().get("graphics_quality", "")) == "High",
				"High preset: 4x MSAA, full scale/particles, grass+glow, persisted")
			g.apply_quality("Ultra")
			_autotest_check(g.current_quality == "Medium"
				and g.get_viewport().msaa_3d == Viewport.MSAA_DISABLED
				and absf(g.sun.directional_shadow_max_distance - 110.0) < 0.01,
				"unknown preset falls back to Medium (shipped defaults)")
			g.cycle_quality()
			_autotest_check(g.current_quality == "High"
				and g._quality_button.text.contains("High"),
				"pause-menu quality button cycles Medium -> High")
			g.set_quality("Medium")
			_autotest_check(str(read_settings.call().get("graphics_quality", ""))
				== "Medium" and (g.village["grass"] as Node3D).visible,
				"Medium restored and persisted for the rest of the autotest")
			g._autotest_step = 12
			g._feel_state = 0
			return
	g._autotest_step += 1


func _autotest_feel() -> void:
	match g._feel_state:
		0:
			g.season_manager.set_season(g.SeasonManagerScript.Season.SUMMER)
			_release_ride_actions()
			g._teleport_bike(Vector3(40, 0.4, 40))
			g.bike.rotation = Vector3.ZERO
			g.bike.call("snap_camera_behind")
			g._feel_frame = Engine.get_physics_frames()
			g._feel_state = 1
		1:
			if g.bike.is_on_floor():
				_release_ride_actions()
				g.bike.set("speed", 0.0)
				g.bike.velocity = Vector3.ZERO
				Input.action_press("pedal_forward")
				g._feel_frame = Engine.get_physics_frames()
				g._feel_state = 2
			elif _phys_elapsed(g._feel_frame) > 2.0:
				_autotest_check(false, "bike lands on the ground after spawn")
		2:
			var elapsed = _phys_elapsed(g._feel_frame)
			if g.bike.speed >= g.bike.max_speed * 0.9:
				_autotest_check(elapsed <= 3.5,
					"bike reaches near top speed within 3.5s (took %.2fs)" % elapsed)
				_autotest_check(g.bike.call("camera_is_behind", 0.7),
					"camera stays behind the bike while riding straight")
				var y: float = g.bike.global_position.y
				_autotest_check(g.bike.is_on_floor() and y > -0.25 and y < 2.5,
					"bike stays on the ground while riding (y=%.2f)" % y)
				g._feel_yaw = g.bike.rotation.y
				Input.action_press("steer_right")
				g._feel_frame = Engine.get_physics_frames()
				g._feel_state = 3
			elif elapsed > 3.5:
				_autotest_check(false, "bike reaches near top speed within 3.5s (only %.1f m/s)" % g.bike.speed)
		3:
			if _phys_elapsed(g._feel_frame) >= 1.0:
				var dyaw = absf(wrapf(g.bike.rotation.y - g._feel_yaw, -PI, PI))
				_autotest_check(rad_to_deg(dyaw) > 40.0,
					"steering turns the bike at speed (%.0f degrees in 1s)" % rad_to_deg(dyaw))
				_autotest_check(g.bike.call("camera_is_behind", 0.45),
					"camera stays behind the bike through a turn")
				_autotest_check(absf(rad_to_deg(g.bike._lean)) > 4.0,
					"bike visibly leans into a turn (%.1f degrees)" % rad_to_deg(g.bike._lean))
				_autotest_check(g.bike._camera.fov > g.bike.camera_fov + 3.0,
					"camera FOV widens smoothly at speed (%.1f)" % g.bike._camera.fov)
				Input.action_release("steer_right")
				Input.action_release("pedal_forward")
				g._feel_state = 4
		4:
			_release_ride_actions()
			g._teleport_bike(Vector3(0, 0.5, -12))
			g.bike.rotation = Vector3.ZERO  # face -Z, into the post office
			g.bike.set("speed", 0.0)
			g.bike.velocity = Vector3.ZERO
			g.bike.call("snap_camera_behind")
			Input.action_press("pedal_forward")
			g._feel_frame = Engine.get_physics_frames()
			g._feel_state = 5
		5:
			if _phys_elapsed(g._feel_frame) >= 2.0:
				var p = g.bike.global_position
				_autotest_check(p.z > -14.7 and p.y > -0.25,
					"bike stops at the post office instead of passing through (pos %s)" % p)
				_autotest_check(int(g.bike.get("bonk_count")) >= 1,
					"riding into the post office bonks softly instead of dead-stopping")
				Input.action_press("pedal_forward")
				Input.action_release("pedal_forward")
				Input.action_press("steer_right")
				g._feel_frame = Engine.get_physics_frames()
				g._feel_state = 12
		12:
			if _phys_elapsed(g._feel_frame) >= 0.8:
				_autotest_check(absf(g.bike.global_position.x) < 0.4,
					"A/D alone does not crawl the bike off a wall (pos %s)" % g.bike.global_position)
				Input.action_press("pedal_forward")
				g._feel_frame = Engine.get_physics_frames()
				g._feel_state = 9
		9:
			if _phys_elapsed(g._feel_frame) >= 1.5:
				var slid: bool = absf(g.bike.global_position.x) > 0.6 and g.bike.global_position.y > -0.25
				_autotest_check(slid, "bike can steer off a wall it is pressed against (pos %s)" % g.bike.global_position)
				_release_ride_actions()
				g._feel_state = 6
		6:
			_release_ride_actions()
			g._teleport_bike(Vector3(-18, 0.5, -16))
			g.bike.rotation = Vector3.ZERO  # face -Z, up the south face of the hill
			g.bike.set("speed", 0.0)
			g.bike.velocity = Vector3.ZERO
			g.bike.call("snap_camera_behind")
			Input.action_press("pedal_forward")
			g._feel_max_y = g.bike.global_position.y
			g._feel_min_y = g.bike.global_position.y
			g._feel_climbed = false
			g._feel_frame = Engine.get_physics_frames()
			g._feel_state = 7
		7:
			g._feel_max_y = maxf(g._feel_max_y, g.bike.global_position.y)
			g._feel_min_y = minf(g._feel_min_y, g.bike.global_position.y)
			if g.bike.is_on_floor() and g.bike.global_position.y > 1.5:
				g._feel_climbed = true
			if _phys_elapsed(g._feel_frame) >= 4.0:
				_autotest_check(g._feel_climbed, "bike can ride up the hill (max y %.2f)" % g._feel_max_y)
				_autotest_check(g._feel_min_y > -1.0, "bike does not fall through the hill (min y %.2f)" % g._feel_min_y)
				_release_ride_actions()
				g._feel_state = 8
		8:
			# Cross the bridge westbound: the river must not stop the bike.
			_release_ride_actions()
			g._teleport_bike(Vector3(-24, 0.5, 18))
			g.bike.rotation = Vector3(0, PI / 2.0, 0)  # face -X, across the bridge
			g.bike.set("speed", 0.0)
			g.bike.velocity = Vector3.ZERO
			g.bike.call("snap_camera_behind")
			Input.action_press("pedal_forward")
			g._feel_frame = Engine.get_physics_frames()
			g._feel_state = 10
		10:
			if _phys_elapsed(g._feel_frame) >= 3.5:
				_autotest_check(g.bike.global_position.x < -36.0,
					"bike can ride across Brook Bridge (pos %s)" % g.bike.global_position)
				_release_ride_actions()
				g._feel_state = 11
				if not g._autotest_failed:
					_autotest_bike_regressions()


func _autotest_bike_regressions() -> void:
	var regression = preload("res://tools/bike_regression.gd").new()
	var results: Array[Dictionary] = await regression.run(g)
	var checks = ["acceleration/braking", "turn circle", "hill climb"]
	for index in results.size():
		if results[index].has("error"):
			_autotest_check(false, "bike regression %s: %s" % [checks[index], results[index]["error"]])
	if g._autotest_failed:
		return
	var straight = results[0]
	var turn = results[1]
	var hill = results[2]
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
	if not g._autotest_failed:
		_autotest_check(g.story_beat(7).get("title", "") != "", "story beats for all 7 days")
		# #270: beat seasons match DAY_SEASONS (Summer day 3, Autumn day 6).
		_autotest_check(str(g.story_beat(3).get("toast", "")).contains("summer")
			and not str(g.story_beat(3).get("title", "")).contains("Spring"),
			"day 3 story beat is summer, not spring flood")
		_autotest_check(str(g.story_beat(6).get("toast", "")).contains("first frost")
			and not str(g.story_beat(6).get("title", "")).contains("Winter"),
			"day 6 story beat is autumn first frost, not winter")
		_autotest_check(g.tutorial_hint() != "" or g.day_cycle.day != 1, "tutorial day hints")
		_autotest_check(g.credits_text().contains("POSTMARK VALLEY"), "credits screen text")
		_autotest_check(g.requests.REQUESTS.size() >= 8, "8-10 side quests")
		_autotest_check(g.dialogue.next_line_ctx("mabel", {"season": "Winter", "day": 6, "trust": 0}).contains("frozen"), "dialogue conditions pick winter line")
		_autotest_check(g.dialogue.choice_for("mabel").get("options", []).size() == 2, "dialogue choices-lite")
		_autotest_check(g.delivery_manager.HOME_IDS.size() >= 12,
			"12-15 deliverable addresses (%d)" % g.delivery_manager.HOME_IDS.size())
		_autotest_check(g.village["delivery_points"].size() == g.delivery_manager.HOME_IDS.size(),
			"every address has a door delivery point")
		_autotest_check(g.village["npcs"].size() >= 13,
			"new residents in-world and talkable (%d)" % g.village["npcs"].size())
		_autotest_check(g.dialogue.next_line("ada", false).length() > 10,
			"new resident dialogue loads from data")
		_autotest_check(g.prompt_glyph("bell") in ["B", "Ⓧ"], "input glyphs switch keyboard/controller")
		_autotest_check(g.villager_anim_state("mabel") in ["idle", "talk", "wave", "walk", "react"], "villager animation states")
		_autotest_check(g.cosmetics.unlocked_of_kind("outfit", {}).size() >= 1, "rider outfit customisation hooks")
		_autotest_check(g.village.has("ambient_life") and g.village["ambient_life"].size() >= 6, "ambient life: cats and ducks")
		_autotest_check(g.village.has("post_office_counter"), "post office front counter")
		_autotest_check(g.village["seasonal_particles"].has("rain"), "weather: spring rain particles")
	if not g._autotest_failed:
		preload("res://scripts/tests/progression_autotest.gd").run(g, _autotest_check)
	if not g._autotest_failed:
		print("AUTOTEST PASS — full game loop verified (%d checks, %.0f fps in this run)" % [
			g._autotest_count, Engine.get_frames_per_second()])
		g.get_tree().quit(0)


func _phys_elapsed(start_frame: int) -> float:
	return float(Engine.get_physics_frames() - start_frame) / float(Engine.physics_ticks_per_second)


func _release_ride_actions() -> void:
	for action in ["pedal_forward", "pedal_back", "steer_left", "steer_right", "brake"]:
		Input.action_release(action)


func _repo_or_pack_file_exists(path: String) -> bool:
	# Editor runs see the source files on disk. Exported builds keep imported
	# screenshots as resources, so FileAccess cannot see the original .jpg.
	# Markdown docs are not packed into the game; the editor autotest still
	# requires those files to be present in the repo.
	if FileAccess.file_exists(path) or ResourceLoader.exists(path):
		return true
	return path.get_extension() == "md" and not OS.has_feature("editor")


func _autotest_check(ok: bool, what: String) -> void:
	g._autotest_count += 1
	if ok:
		print("AUTOTEST OK: ", what)
	else:
		print("AUTOTEST FAIL: ", what)
		g._autotest_failed = true
		g.get_tree().quit(1)
