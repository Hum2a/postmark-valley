# Filesystem regression checks run by --autotest in their own user:// subdirectory.
extends RefCounted

const Saves := preload("res://scripts/save_system.gd")


static func run() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var dir := "user://save-recovery-autotest-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(dir) != OK:
		_check(results, false, "could create isolated save recovery fixtures")
		return results

	var primary := dir.path_join("slot1.json")
	var backup := primary + ".bak"
	var pending := primary + ".tmp"
	var backup_pending := backup + ".tmp"
	var second := dir.path_join("slot2.json")
	var legacy := dir.path_join("savegame.json")
	var initial := {"day": 2, "season": 0, "delivery": {}}
	var next := {"day": 3, "season": 1, "delivery": {}}
	var replacement := {"day": 4, "season": 1, "delivery": {}}

	var first_ok := Saves._write_slot_at(primary, legacy, 1, initial, 4.5)
	var first_text := FileAccess.get_file_as_string(primary)
	var second_ok := Saves._write_slot_at(primary, legacy, 1, next, 5.5)
	var saved := Saves._read_slot_at(primary, legacy, 1)
	_check(results, first_ok and second_ok and _day(saved) == 3
		and not saved.get("recovered", false) and not FileAccess.file_exists(pending)
		and not FileAccess.file_exists(backup_pending)
		and FileAccess.get_file_as_string(backup) == first_text,
		"new saves replace the primary and keep the exact preceding save as backup")

	_store(pending, JSON.stringify(Saves.wrap_save({"day": 99}, 1, 0.0)))
	_store(primary, '{"version":3,"game":')
	var recovered := Saves._read_slot_at(primary, legacy, 1)
	_check(results, _day(recovered) == 2 and recovered.get("recovered", false)
		and is_equal_approx(float(recovered.get("metadata", {}).get("play_time", 0.0)), 4.5),
		"truncated primary recovers readable backup and ignores stale pending file")
	var replacement_ok := Saves._write_slot_at(primary, legacy, 1, replacement, 6.5)
	_check(results, replacement_ok and _day(Saves._read_slot_at(primary, legacy, 1)) == 4
		and FileAccess.get_file_as_string(backup) == first_text,
		"writing after corruption does not rotate the damaged primary into the backup")

	_store(primary, '{"version":3,"game":[]}')
	_check(results, _day(Saves._read_slot_at(primary, legacy, 1)) == 2,
		"malformed JSON save payload recovers without a script type error")
	DirAccess.remove_absolute(primary)
	_check(results, _day(Saves._read_slot_at(primary, legacy, 1)) == 2
		and not Saves._read_slot_at(second, legacy, 2).get("ok", false),
		"missing primary recovers its own backup, never another slot's")
	var stopped := DirAccess.make_dir_absolute(primary) == OK
	_check(results, stopped and not Saves._write_slot_at(primary, legacy, 1, replacement, 6.5)
		and FileAccess.get_file_as_string(backup) == first_text
		and not FileAccess.file_exists(pending), "failed primary replacement preserves a readable backup")
	DirAccess.remove_absolute(primary)

	_store(primary, '{"version":99,"game":{"day":8}}')
	var future := Saves._read_slot_at(primary, legacy, 1)
	_check(results, future.get("future", false)
		and str(future.get("error", "")).contains("newer version")
		and not Saves._write_slot_at(primary, legacy, 1, next, 0.0)
		and FileAccess.get_file_as_string(primary) == '{"version":99,"game":{"day":8}}',
		"future primary is refused, not silently bypassed or overwritten")
	_store(primary, '{"version":3,"game":null}')
	_store(backup, 'false')
	_check(results, not Saves._read_slot_at(primary, legacy, 1).get("ok", false),
		"two damaged copies fail cleanly")

	DirAccess.remove_absolute(primary)
	DirAccess.remove_absolute(backup)
	_store(legacy, '{"version":2,"day":7,"season":2,"delivery":{}}')
	var unopened_second := Saves._read_slot_at(second, legacy, 2)
	var upgraded := Saves._read_slot_at(primary, legacy, 1)
	_check(results, not unopened_second.get("ok", false) and _day(upgraded) == 7
		and upgraded.get("migrated", false) and not Saves._read_slot_at(primary, legacy, 1).get("migrated", true)
		and FileAccess.file_exists(legacy),
		"legacy migration writes slot 1 once without consuming the original")
	var staged := DirAccess.make_dir_absolute(backup_pending) == OK
	_check(results, staged and not Saves._write_slot_at(primary, legacy, 1, initial, 0.0)
		and _day(Saves._read_slot_at(primary, legacy, 1)) == 7
		and not FileAccess.file_exists(pending), "failed backup staging leaves the primary untouched")

	for path in [primary, backup, pending, backup_pending, second, legacy]:
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			DirAccess.remove_absolute(path)
	_check(results, DirAccess.remove_absolute(dir) == OK, "isolated save fixtures cleaned up")
	return results


static func _day(result: Dictionary) -> int:
	return int(result.get("game", {}).get("day", -1))


static func _store(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(contents)
		file.close()


static func _check(results: Array[Dictionary], ok: bool, words: String) -> void:
	results.append({"ok": ok, "words": "save recovery: " + words})
