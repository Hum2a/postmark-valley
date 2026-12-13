# ResidentData — loads homes, residents and dialogue from data/residents/*.json.
# Adding a resident is now adding a JSON file (with the next "order"), not
# editing code. Files are sorted by "order" so rounds stay deterministic.
extends RefCounted
class_name ResidentData

const DATA_DIR: String = "res://data/residents"

static var _cache: Array = []

static func all() -> Array:
	if not _cache.is_empty():
		return _cache
	var entries: Array = []
	var dir := DirAccess.open(DATA_DIR)
	if dir == null:
		push_error("Resident data folder missing: " + DATA_DIR)
		return entries
	for file_name in dir.get_files():
		if not file_name.ends_with(".json"):
			continue
		var file := FileAccess.open(DATA_DIR.path_join(file_name), FileAccess.READ)
		if file == null:
			continue
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("home_id"):
			entries.append(parsed)
		else:
			push_error("Bad resident data file: " + file_name)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("order", 999)) < int(b.get("order", 999)))
	_cache = entries
	return entries

static func home_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in all():
		ids.append(str(entry["home_id"]))
	return ids

static func home_names() -> Dictionary:
	var names: Dictionary = {}
	for entry in all():
		names[str(entry["home_id"])] = str(entry.get("home_name", entry["home_id"]))
	return names

static func resident_names() -> Dictionary:
	var names: Dictionary = {}
	for entry in all():
		names[str(entry["home_id"])] = str(entry.get("resident_name", "the resident"))
	return names

static func people() -> Dictionary:
	var result: Dictionary = {}
	for entry in all():
		var person_id := str(entry.get("person_id", ""))
		var dialogue: Dictionary = entry.get("dialogue", {})
		if person_id != "" and not dialogue.is_empty():
			result[person_id] = dialogue
	return result

static func home_for_person(person_id: String) -> String:
	for entry in all():
		if str(entry.get("person_id", "")) == person_id:
			return str(entry["home_id"])
	return ""

static func entry_for_home(home_id: String) -> Dictionary:
	for entry in all():
		if str(entry["home_id"]) == home_id:
			return entry
	return {}
