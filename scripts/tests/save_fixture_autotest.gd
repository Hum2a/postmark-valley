extends RefCounted

const Saves = preload("res://scripts/save_system.gd")

static func run(check: Callable) -> void:
	for fixture: Dictionary in [
		{"file": "v2.json", "slot": 1, "day": 4, "season": 1, "trust": 2, "legacy": true},
		{"file": "v3.json", "slot": 3, "day": 19, "season": 3, "trust": 4, "legacy": false},
	]:
		var name: String = fixture.file
		var isolated := Saves.begin_autotest_sandbox()
		check.call(isolated, "save fixture %s: isolate from player data" % name)
		if not isolated:
			continue
		var bytes := FileAccess.get_file_as_bytes("res://tests/saves/" + name)
		var slot: int = fixture.slot
		var path := Saves.legacy_path() if fixture.legacy else Saves.slot_path(slot)
		var dest := FileAccess.open(path, FileAccess.WRITE)
		var written := not bytes.is_empty() and dest != null
		if written:
			written = dest.store_buffer(bytes)
			dest.close()
		check.call(written, "save fixture %s: stage frozen bytes" % name)
		if written:
			var result := Saves.read_slot(slot)
			var game: Dictionary = result.get("game", {})
			check.call(result.get("ok", false) and result.get("migrated", false) == fixture.legacy
				and game.get("day") == fixture.day and game.get("season") == fixture.season
				and game.get("delivery", {}).get("trust") == fixture.trust,
				"save fixture %s: load progression from disk" % name)
			var reopened := Saves.read_slot(slot)
			check.call(reopened.get("ok", false) and not reopened.get("migrated", true)
				and reopened.get("game") == game and (fixture.legacy
				or reopened.get("metadata", {}).get("play_time") == 152.5),
				"save fixture %s: reopen the current-format save" % name)
		check.call(Saves.end_autotest_sandbox(), "save fixture %s: clean sandbox" % name)
