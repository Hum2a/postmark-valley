# Dialogue — villagers' chat lines, cycled per person.
# Lines react to the season and to whether the garden gate is open,
# so the village feels like it notices what the postman does.
extends Node
class_name Dialogue

const PEOPLE: Dictionary = {
	"mabel": {
		"name": "Mabel",
		"lines": [
			"Morning, dear! Parcels for the cottages today — mind how you go.",
			"The riverside path floods something awful in spring rain. The bridge stays dry, though.",
			"Come winter, the pond freezes solid. Best shortcut in the village.",
			"You've a kind face. The village notices things like that.",
		],
		"gate_line": "The garden gate's open for you now — mind my roses as you pass.",
	},
	"tom": {
		"name": "Old Tom",
		"lines": [
			"Hill's steeper than it looks. Keep pedalling, you'll get up her.",
			"Sheep don't care for bicycles. Or postmen. Or much, really.",
			"Winter makes that hill a skating rink. Slow and steady, lad.",
			"View from the summit bench is worth the climb. Best in the valley.",
		],
		"gate_line": "Heard Mabel opened her gate for you. High honour, that.",
	},
	"priya": {
		"name": "Priya",
		"lines": [
			"Shop's open all day if you need a breather between rounds.",
			"Orchard cottage gets the most parcels. Seeds, mostly. And jam jars.",
			"Autumn leaves on the paths — pretty, but slippery. Brake early.",
			"You ring that bell and half the village looks up. It's nice.",
		],
		"gate_line": "Everyone's talking about the garden shortcut. You're one of us now.",
	},
}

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
