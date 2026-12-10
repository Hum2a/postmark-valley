# Dialogue — the slice's one NPC (Mabel, on the village green).
# 3-4 short chat lines, cycled in order. No dialogue system beyond this yet.
extends Node
class_name Dialogue

const NPC_NAME: String = "Mabel"
const LINES: Array[String] = [
	"Morning! Three parcels today — the cottages are waiting.",
	"The riverside path floods something awful in spring rain. Take the hill instead.",
	"Come winter, the pond freezes solid. Best shortcut in the village.",
	"First delivery done? The garden gate's open for you now — mind the roses.",
]

var _index: int = 0

func next_line() -> String:
	var line: String = LINES[_index % LINES.size()]
	_index += 1
	return line

func reset() -> void:
	_index = 0
