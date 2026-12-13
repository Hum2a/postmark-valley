# SaveSystem — save format v3: 3 slots, each with friendly metadata.
# A v2 save (the old single user://savegame.json) is migrated into slot 1
# automatically. A save from a newer version of the game is refused with a
# friendly message instead of being half-loaded and corrupted.
extends RefCounted
class_name SaveSystem

const VERSION: int = 3
const SLOT_COUNT: int = 3
const LEGACY_PATH: String = "user://savegame.json"
const BROKEN_SAVE: String = "That save file looks broken — starting fresh is safest."


static var _autotest_root := ""

static func slot_path(slot: int) -> String:
	var folder := "user://" if _autotest_root.is_empty() else _autotest_root + "/"
	return folder + ("savegame_slot%d.json" % clampi(slot, 1, SLOT_COUNT))

static func legacy_path() -> String:
	return LEGACY_PATH if _autotest_root.is_empty() else _autotest_root + "/savegame.json"

static func begin_autotest_sandbox() -> bool:
	# Never redirect saves during normal play. Tests use a new empty directory,
	# including when a local player invokes --autotest in their regular profile.
	if not _autotest_root.is_empty() or ("--autotest" not in OS.get_cmdline_user_args()
			and "--autotest" not in OS.get_cmdline_args()):
		return false
	var folder := "user://autotest-progression-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var absolute := ProjectSettings.globalize_path(folder)
	if DirAccess.dir_exists_absolute(absolute) or DirAccess.make_dir_absolute(absolute) != OK:
		return false
	_autotest_root = folder
	return true

static func end_autotest_sandbox() -> bool:
	if _autotest_root.is_empty():
		return false
	var absolute := ProjectSettings.globalize_path(_autotest_root)
	_autotest_root = ""
	var ok := true
	for name: String in DirAccess.get_files_at(absolute):
		if DirAccess.remove_absolute(absolute.path_join(name)) != OK:
			ok = false
	return DirAccess.remove_absolute(absolute) == OK and ok


static func wrap_save(game: Dictionary, slot: int, play_time: float) -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	return {
		"version": VERSION,
		"slot": clampi(slot, 1, SLOT_COUNT),
		"metadata": {
			"day": int(game.get("day", 1)),
			"season": int(game.get("season", 0)),
			"play_time": play_time,
			"timestamp": now,
		},
		"game": game,
	}


static func _number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or (typeof(value) == TYPE_FLOAT and is_finite(value))


# Reject unexpected top-level field types before handing a corrupt save to the game.
# Missing fields still use the existing load defaults, including for older versions.
static func _valid_game(game: Variant) -> bool:
	if typeof(game) != TYPE_DICTIONARY or game.is_empty():
		return false
	for key in ["day", "season", "time_of_day", "play_time", "bike_yaw"]:
		if game.has(key) and not _number(game[key]):
			return false
	for key in ["delivery", "requests", "collectibles", "cosmetics"]:
		if game.has(key) and typeof(game[key]) != TYPE_DICTIONARY:
			return false
	if game.has("bike_position"):
		var position: Variant = game["bike_position"]
		if typeof(position) != TYPE_ARRAY:
			return false
		for coordinate in position:
			if not _number(coordinate):
				return false
	return true


# Pure, so the autotest can feed it old/future saves without touching real files.
static func migrate(parsed: Variant) -> Dictionary:
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": BROKEN_SAVE}
	var data: Dictionary = parsed
	var version: Variant = data.get("version", 2)
	if not _number(version):
		return {"ok": false, "error": BROKEN_SAVE}
	if version > VERSION:
		return {"ok": false, "future": true,
			"error": "That save is from a newer version of Postmark Valley — update the game to load it."}
	if version == VERSION:
		var game: Variant = data.get("game", {})
		var metadata: Variant = data.get("metadata", {})
		if not _valid_game(game) or typeof(metadata) != TYPE_DICTIONARY:
			return {"ok": false, "error": BROKEN_SAVE}
		for key in ["day", "season", "play_time", "timestamp"]:
			if metadata.has(key) and not _number(metadata[key]):
				return {"ok": false, "error": BROKEN_SAVE}
		return {"ok": true, "game": game, "metadata": metadata, "migrated": false}
	# v2 (or older): the whole file was the game state. A random JSON object is not a legacy save.
	if (version != int(version) or not _valid_game(data)
		or not (data.has("day") or data.has("season") or data.has("delivery"))):
		return {"ok": false, "error": BROKEN_SAVE}
	return {"ok": true, "game": data, "migrated": true,
		"metadata": {"day": int(data.get("day", 1)), "season": int(data.get("season", 0)),
			"play_time": 0.0, "timestamp": 0}}


static func _read_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Could not open that save file."}
	var length := file.get_length()
	var contents := file.get_buffer(length)
	file.close()
	if contents.size() != length or contents.is_empty():
		return {"ok": false, "error": BROKEN_SAVE}
	var result := migrate(JSON.parse_string(contents.get_string_from_utf8()))
	if result.get("ok", false):
		result["contents"] = contents
	return result


# Pending files are in the same directory as the file they will replace.
# Do not move them into place until the write has completed and been flushed.
static func _write_pending(path: String, contents: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_buffer(contents)
	file.flush()
	var status := file.get_error()
	file.close()
	if not written or status != OK:
		DirAccess.remove_absolute(path)
		return false
	return true


static func _write_failed(slot: int, stage: String) -> bool:
	push_warning("Could not save slot %d (%s)." % [slot, stage])
	return false


static func write_slot(slot: int, game: Dictionary, play_time: float) -> bool:
	slot = clampi(slot, 1, SLOT_COUNT)
	return _write_slot_at(slot_path(slot), legacy_path(), slot, game, play_time)


static func _write_slot_at(path: String, legacy: String, slot: int, game: Dictionary, play_time: float) -> bool:
	var backup := path + ".bak"
	var pending := path + ".tmp"
	var previous := _read_file(path) if FileAccess.file_exists(path) else {}
	if previous.get("future", false):
		return _write_failed(slot, "the current save needs a newer game version")
	if not previous.get("ok", false) and FileAccess.file_exists(backup):
		if _read_file(backup).get("future", false):
			return _write_failed(slot, "the backup needs a newer game version")
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(backup) and slot == 1:
		if FileAccess.file_exists(legacy) and _read_file(legacy).get("future", false):
			return _write_failed(slot, "the legacy save needs a newer game version")
	if not _valid_game(game) or not is_finite(play_time):
		return _write_failed(slot, "invalid save data")
	var contents := JSON.stringify(wrap_save(game, slot, play_time)).to_utf8_buffer()
	if not _write_pending(pending, contents):
		return _write_failed(slot, "could not write the temporary file")
	if previous.get("ok", false):
		var backup_pending := backup + ".tmp"
		if not _write_pending(backup_pending, previous["contents"]):
			DirAccess.remove_absolute(pending)
			return _write_failed(slot, "could not write the backup")
		if DirAccess.rename_absolute(backup_pending, backup) != OK:
			DirAccess.remove_absolute(backup_pending)
			DirAccess.remove_absolute(pending)
			return _write_failed(slot, "could not replace the backup")
	# Some platforms remove the destination before moving; the readable previous
	# copy is already in .bak. An unusable primary never replaces a good backup.
	if DirAccess.rename_absolute(pending, path) != OK:
		DirAccess.remove_absolute(pending)
		return _write_failed(slot, "could not replace the save file")
	return true


static func read_slot(slot: int) -> Dictionary:
	slot = clampi(slot, 1, SLOT_COUNT)
	return _read_slot_at(slot_path(slot), legacy_path(), slot)


static func _read_slot_at(path: String, legacy: String, slot: int) -> Dictionary:
	var backup := path + ".bak"
	var result := {"ok": false, "error": "No save in slot %d yet." % slot}
	if FileAccess.file_exists(path):
		result = _read_file(path)
	if not result.get("ok", false) and not result.get("future", false):
		if FileAccess.file_exists(backup):
			result = _read_file(backup)
			if result.get("ok", false):
				result["recovered"] = true
		# Legacy is a first-run migration, never a substitute for a damaged active slot.
		elif slot == 1 and not FileAccess.file_exists(path) and FileAccess.file_exists(legacy):
			result = _read_file(legacy)
	if result.get("ok", false):
		result.erase("contents")
		if result.get("migrated", false):
			# Do not consume the old bytes if the upgrade cannot be written.
			_write_slot_at(path, legacy, slot, result["game"], 0.0)
	return result


static func slot_metadata(slot: int) -> Dictionary:
	var result := read_slot(slot)
	if not result.get("ok", false):
		return {}
	return result.get("metadata", {})


static func any_save_exists() -> bool:
	if FileAccess.file_exists(legacy_path()):
		return true
	for slot in range(1, SLOT_COUNT + 1):
		var path := slot_path(slot)
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
			return true
	return false
