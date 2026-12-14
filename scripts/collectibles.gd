# Collectibles — lost stamps around the valley (MUD-194).
# Locations are data (data/stamps.json); some sit on season routes, so they
# are only reachable when that route is open. Collected stamps fill the
# album page in the journal.
extends Node
class_name Collectibles

signal stamp_collected(stamp_id: String, stamp_name: String, found: int, total: int)

var STAMPS: Array = _load_stamps()
var collected: Array = []

static func _load_stamps() -> Array:
	var file := FileAccess.open("res://data/stamps.json", FileAccess.READ)
	if file == null:
		push_error("Stamp data missing")
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if typeof(parsed) == TYPE_ARRAY else []

func total() -> int:
	return STAMPS.size()

func found() -> int:
	return collected.size()

func is_collected(stamp_id: String) -> bool:
	return collected.has(stamp_id)

func collect(stamp_id: String) -> bool:
	if is_collected(stamp_id):
		return false
	for entry in STAMPS:
		if str(entry["id"]) == stamp_id:
			collected.append(stamp_id)
			stamp_collected.emit(stamp_id, str(entry.get("name", stamp_id)),
				found(), total())
			return true
	return false

func season_route_count() -> int:
	var n := 0
	for entry in STAMPS:
		if str(entry.get("season_route", "")) != "":
			n += 1
	return n

func album_text() -> String:
	var lines: Array[String] = [tr("Stamp album: %d of %d lost stamps found") % [found(), total()]]
	for entry in STAMPS:
		lines.append("%s %s" % ["★" if is_collected(str(entry["id"])) else "☆",
			str(entry.get("name", entry["id"]))])
	return "\n".join(lines)

func album_summary() -> String:
	var names: Array[String] = []
	for entry in STAMPS:
		if is_collected(str(entry["id"])):
			names.append(str(entry.get("name", entry["id"])))
	return tr("Stamp album: %d of %d found%s") % [found(), total(),
		"" if names.is_empty() else " — " + ", ".join(names)]


func state_dict() -> Dictionary:
	return {"collected": collected.duplicate()}

func load_state_dict(state: Dictionary) -> void:
	collected.clear()
	for stamp_id in state.get("collected", []):
		if not is_collected(str(stamp_id)):
			collected.append(str(stamp_id))

func reset_game() -> void:
	collected.clear()
