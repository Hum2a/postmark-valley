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
	return lines[i % lines.size()]


func reset() -> void:
	_index.clear()
