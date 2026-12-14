# SortingGame — the post office pigeonhole moment (MUD-187).
# Pure logic, no UI: today's mail starts unsorted; dropping a letter in the
# right pigeonhole sorts it. Wrong hole is a gentle "not that one" — never
# timed, never a fail state. Auto-sort and skip are first-class.
extends RefCounted
class_name SortingGame

var items: Array = []  # [{home_id, type, sorted}]
var skipped: bool = false

func setup(targets: Array, mail: Dictionary) -> void:
	items.clear()
	skipped = false
	for home_id in targets:
		items.append({"home_id": str(home_id),
			"type": str(mail.get(home_id, "parcel")), "sorted": false})

func sort_item(home_id: String, hole_home_id: String) -> bool:
	if home_id != hole_home_id:
		return false
	for item in items:
		if item["home_id"] == home_id and not item["sorted"]:
			item["sorted"] = true
			return true
	return false

func auto_sort() -> void:
	for item in items:
		item["sorted"] = true

func skip() -> void:
	skipped = true
	auto_sort()

func sorted_count() -> int:
	var n := 0
	for item in items:
		if item["sorted"]:
			n += 1
	return n

func is_complete() -> bool:
	return items.size() > 0 and sorted_count() == items.size()

func progress_text() -> String:
	return tr("%d of %d sorted") % [sorted_count(), items.size()]
