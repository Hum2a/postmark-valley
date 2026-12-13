# SaveSystem — save format v3: 3 slots, each with friendly metadata.
# A v2 save (the old single user://savegame.json) is migrated into slot 1
# automatically. A save from a newer version of the game is refused with a
# friendly message instead of being half-loaded and corrupted.
extends RefCounted
class_name SaveSystem

const VERSION: int = 3
const SLOT_COUNT: int = 3
const LEGACY_PATH: String = "user://savegame.json"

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

# Returns {ok, game, metadata, migrated, error}. Pure, so the autotest can
# feed it old/future saves without touching real files.
static func migrate(parsed: Variant) -> Dictionary:
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "That save file looks broken — starting fresh is safest."}
	var data: Dictionary = parsed
	var version := int(data.get("version", 2))
	if version > VERSION:
		return {"ok": false, "error": "That save is from a newer version of Postmark Valley — update the game to load it."}
	if version == VERSION:
		var game: Dictionary = data.get("game", {})
		if game.is_empty():
			return {"ok": false, "error": "That save file looks broken — starting fresh is safest."}
		return {"ok": true, "game": game, "metadata": data.get("metadata", {}), "migrated": false}
	# v2 (or older): the whole file was the game state.
	return {"ok": true, "game": data, "migrated": true,
		"metadata": {"day": int(data.get("day", 1)), "season": int(data.get("season", 0)),
			"play_time": 0.0, "timestamp": 0}}

static func write_slot(slot: int, game: Dictionary, play_time: float) -> bool:
	var file := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if file == null:
		push_error("Could not open save slot %d for writing." % slot)
		return false
	file.store_string(JSON.stringify(wrap_save(game, slot, play_time)))
	file.close()
	return true

static func read_slot(slot: int) -> Dictionary:
	var path := slot_path(slot)
	# First run after updating: an old v2 save becomes slot 1.
	if not FileAccess.file_exists(path):
		if slot == 1 and FileAccess.file_exists(legacy_path()):
			path = legacy_path()
		else:
			return {"ok": false, "error": "No save in slot %d yet." % slot}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Could not open that save file."}
	var text := file.get_as_text()
	file.close()
	if text.strip_edges() == "":
		return {"ok": false, "error": "That save file looks broken — starting fresh is safest."}
	var parsed: Variant = JSON.parse_string(text)
	var result := migrate(parsed)
	if result.get("ok", false) and result.get("migrated", false):
		# Persist the upgrade so the legacy file is only read once.
		write_slot(1, result["game"], 0.0)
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
		if FileAccess.file_exists(slot_path(slot)):
			return true
	return false
