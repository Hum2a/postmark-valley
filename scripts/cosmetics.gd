# Cosmetics — bike paint/bell/basket unlocked by trust (MUD-195).
# Original designs only; data in data/cosmetics.json. No stats, just looks.
extends Node
class_name Cosmetics

var COSMETICS: Array = _load_cosmetics()
var selected: Dictionary = {"paint": "paint_postbox_red", "bell": "bell_brass",
	"basket": "basket_wicker"}

static func _load_cosmetics() -> Array:
	var file := FileAccess.open("res://data/cosmetics.json", FileAccess.READ)
	if file == null:
		push_error("Cosmetics data missing")
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if typeof(parsed) == TYPE_ARRAY else []

func definition(cosmetic_id: String) -> Dictionary:
	for entry in COSMETICS:
		if str(entry["id"]) == cosmetic_id:
			return entry
	return {}

func is_unlocked(entry: Dictionary, trust_by_home: Dictionary) -> bool:
	var unlock: Dictionary = entry.get("unlock", {})
	if unlock.is_empty():
		return true
	return int(trust_by_home.get(str(unlock.get("home_id", "")), 0)) \
		>= int(unlock.get("level", 999))

func unlocked_of_kind(kind: String, trust_by_home: Dictionary) -> Array:
	var result: Array = []
	for entry in COSMETICS:
		if str(entry["kind"]) == kind and is_unlocked(entry, trust_by_home):
			result.append(entry)
	return result

# Cycle to the next unlocked cosmetic of this kind; returns its entry.
func cycle(kind: String, trust_by_home: Dictionary) -> Dictionary:
	var options := unlocked_of_kind(kind, trust_by_home)
	if options.is_empty():
		return {}
	var index := 0
	for i in options.size():
		if str(options[i]["id"]) == str(selected.get(kind, "")):
			index = (i + 1) % options.size()
	selected[kind] = str(options[index]["id"])
	return options[index]

func state_dict() -> Dictionary:
	return {"selected": selected.duplicate()}

func load_state_dict(state: Dictionary) -> void:
	var saved: Dictionary = state.get("selected", {})
	for kind in selected.keys():
		if definition(str(saved.get(kind, ""))).size() > 0:
			selected[kind] = str(saved[kind])

func reset_game() -> void:
	selected = {"paint": "paint_postbox_red", "bell": "bell_brass",
		"basket": "basket_wicker"}
