extends RefCounted
# Test-only regression scenarios for the headless harness. Run after the
# existing smoke and ride checks so these fixtures cannot affect them.

const Saves = preload("res://scripts/save_system.gd")
const QUEST_ID := "mabel_jam"

static func run(game: Node, check: Callable) -> void:
	var isolated := Saves.begin_autotest_sandbox()
	check.call(isolated, "progression: create isolated save directory")
	if not isolated:
		return
	var original_slot: int = game.current_slot
	# These synchronous assertions end the process without waiting for audio
	# playback. Suppress fixture SFX only; don't write to sound settings.
	var originally_muted: bool = game.audio.muted
	game.audio.muted = true
	_legacy_migration(check)
	_slots_and_progression(game, check)
	game.current_slot = original_slot
	game.audio.muted = originally_muted
	check.call(Saves.end_autotest_sandbox(), "progression: remove isolated save fixtures")
	preload("res://scripts/tests/save_fixture_autotest.gd").run(check)


static func _write(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var wrote := file.store_buffer(bytes)
	file.close()
	return wrote


static func _legacy_migration(check: Callable) -> void:
	var game := {"version": 2, "day": 4, "season": 1,
		"delivery": {"trust": 2, "garden_shortcut_open": true}}
	var bytes := JSON.stringify(game).to_utf8_buffer()
	var written := _write(Saves.legacy_path(), bytes)
	check.call(written, "progression: write legacy fixture")
	if not written:
		return
	var migrated := Saves.read_slot(1)
	check.call(migrated.get("ok", false) and migrated.get("migrated", false),
		"progression: reading the legacy file upgrades it on disk")
	var reloaded := Saves.read_slot(1)
	check.call(reloaded.get("ok", false) and not reloaded.get("migrated", true)
		and int(reloaded.get("metadata", {}).get("day", 0)) == 4
		and int(reloaded.get("metadata", {}).get("season", 0)) == 1,
		"progression: the second read uses persisted v3 metadata")
	check.call(FileAccess.get_file_as_bytes(Saves.legacy_path()) == bytes,
		"progression: migration leaves the legacy source intact")
	var delivery = preload("res://scripts/delivery_manager.gd").new()
	delivery.load_state_dict(reloaded.get("game", {}).get("delivery", {}))
	check.call(delivery.trust == 2 and delivery.trust_for("rose_cottage") == 1
		and delivery.has_unlock("garden_gate") and delivery.garden_shortcut_open,
		"progression: migrated village trust and garden gate still work")
	delivery.free()


static func _slots_and_progression(game: Node, check: Callable) -> void:
	var delivery = game.delivery_manager
	var requests = game.requests
	delivery.reset_game()
	requests.reset_game()
	game.ending_shown = false
	game.free_roam = false
	game.debug_jump_to_day(6)
	game.day_cycle.time_of_day = 17.25
	var unlocks: Array[String] = []
	var capture := func(id: String, _description: String) -> void: unlocks.append(id)
	delivery.unlock_gained.connect(capture)
	delivery.gain_trust("hilltop_cottage", 1, "chat")
	check.call(not delivery.has_unlock("hill_signpost") and unlocks.is_empty(),
		"progression: hill sign and signal stay locked below the resident threshold")
	check.call(requests.start(QUEST_ID), "progression: accept Mabel's request")
	requests.handle_event({"type": "visit", "person_id": "mabel"})
	check.call(requests.current_step(QUEST_ID).get("type", "") == "deliver",
		"progression: out-of-order visit does not skip the delivery")
	requests.handle_event({"type": "deliver", "home_id": "orchard_cottage"})
	check.call(game.save_game(2), "progression: save Saturday with unfinished request to slot 2")
	# Sunday auto-saves must not overwrite Saturday’s independent checkpoint.
	game.current_slot = 3

	game.start_next_day()
	check.call(game.day_cycle.day == 7 and game.day_cycle.time_string() == "08:00"
		and game.day_cycle.calendar_text() == "Sunday (Day 7 of 7)"
		and game.day_cycle.days_left() == 0 and game.season_manager.season_name() == "Winter",
		"progression: Saturday advances to Sunday morning and winter")
	delivery.gain_trust("hilltop_cottage", 1, "chat")
	delivery.gain_trust("hilltop_cottage", 1, "chat")
	check.call(delivery.trust_for("hilltop_cottage") == 2 and unlocks == ["hill_signpost"],
		"progression: next-day chat unlocks the sign once; repeats grant no trust")
	requests.handle_event({"type": "visit", "person_id": "mabel"})
	check.call(delivery.trust_for("rose_cottage") == 1 and delivery.has_unlock("garden_gate"),
		"progression: completing the request applies its actual trust reward and gate")
	check.call(game.save_game(3), "progression: save Sunday with completed request to slot 3")
	game.start_next_day()
	check.call(game.ending_shown and not game.free_roam and game.day_cycle.day == 7
		and game.day_cycle.paused, "progression: advancing Sunday shows the ending without day 8")
	game.start_next_day()
	check.call(game.free_roam and game.day_cycle.day == 7,
		"progression: continuing from the ending starts free roam on Sunday")

	check.call(game.load_game(2) and game.current_slot == 2 and game.day_cycle.day == 6
		and is_equal_approx(game.day_cycle.time_of_day, 17.25) and not game.free_roam,
		"progression: Saturday slot reloads without Sunday's calendar or ending state")
	check.call(delivery.trust_for("hilltop_cottage") == 1
		and not delivery.has_unlock("hill_signpost") and not delivery.has_unlock("garden_gate")
		and requests.current_step(QUEST_ID).get("type", "") == "visit",
		"progression: Saturday independently restores trust, unlocks and mid-quest step")
	unlocks.clear()
	check.call(game.load_game(3) and game.current_slot == 3 and game.day_cycle.day == 7
		and game.ending_shown and game.free_roam,
		"progression: Sunday slot independently restores ending and free roam")
	check.call(delivery.trust_for("hilltop_cottage") == 2 and delivery.has_unlock("hill_signpost")
		and delivery.garden_shortcut_open and unlocks.is_empty(),
		"progression: persisted unlocks restore without replaying reward signals")
	var trust_before: int = delivery.trust
	requests.handle_event({"type": "visit", "person_id": "mabel"})
	check.call(requests.completed.has(QUEST_ID) and not requests.start(QUEST_ID)
		and delivery.trust == trust_before, "progression: reloaded completed request cannot reward twice")
	delivery.unlock_gained.disconnect(capture)
