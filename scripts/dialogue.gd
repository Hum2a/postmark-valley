# Dialogue — villagers' chat lines (from data/residents/*.json), cycled per person.
# Lines react to the season and to whether the garden gate is open,
# so the village feels like it notices what the postman does.
extends Node
class_name Dialogue

const ResidentDataScript := preload("res://scripts/resident_data.gd")

# Loaded from data/residents/*.json, kept under the old name for callers.
var PEOPLE: Dictionary = ResidentDataScript.people()

var _index: Dictionary = {}


func person_name(person_id: String) -> String:
	return PEOPLE.get(person_id, {}).get("name", person_id)


func next_line(person_id: String, gate_open: bool) -> String:
	var person: Dictionary = PEOPLE.get(person_id, {})
	if person.is_empty():
		return "..."
	var lines: Array = person["lines"].duplicate()
	if gate_open:
		lines.append(person["gate_line"])
	var i: int = int(_index.get(person_id, 0))
	_index[person_id] = i + 1
	return tr(lines[i % lines.size()])


func reset() -> void:
	_index.clear()


# Dialogue v2 (#13): condition-based lines, choices-lite, typewriter.
# Conditions in data: {"season": "winter"|"spring"|..., "min_day": n,
# "min_trust": n, "text": "..."} under dialogue.conditional_lines.
# Choices: dialogue.choice = {"prompt": "...", "options": ["...", "..."],
# "replies": ["...", "..."]} — flavour only, no branching trees.

func _condition_met(cond: Dictionary, ctx: Dictionary) -> bool:
	if cond.has("season") and str(cond["season"]).to_lower() != str(ctx.get("season", "")).to_lower():
		return false
	if cond.has("min_day") and int(ctx.get("day", 1)) < int(cond["min_day"]):
		return false
	if cond.has("min_trust") and int(ctx.get("trust", 0)) < int(cond["min_trust"]):
		return false
	return true


func next_line_ctx(person_id: String, ctx: Dictionary) -> String:
	var person: Dictionary = PEOPLE.get(person_id, {})
	if person.is_empty():
		return "..."
	for cond in person.get("conditional_lines", []):
		if _condition_met(cond, ctx):
			return tr(str(cond.get("text", "...")))
	return next_line(person_id, bool(ctx.get("gate_open", false)))


func choice_for(person_id: String) -> Dictionary:
	var choice: Dictionary = PEOPLE.get(person_id, {}).get("choice", {}).duplicate(true)
	if not choice.is_empty():
		choice["prompt"] = tr(str(choice.get("prompt", "")))
		choice["options"] = choice.get("options", []).map(func(o: String) -> String: return tr(o))
		choice["replies"] = choice.get("replies", []).map(func(r: String) -> String: return tr(r))
	return choice


static func typewriter_text(full: String, elapsed: float, chars_per_second: float = 45.0) -> String:
	var count := mini(full.length(), int(elapsed * chars_per_second))
	return full.substr(0, count)
