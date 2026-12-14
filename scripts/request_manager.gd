# RequestManager — small favours (MUD-191). A request is data: an offer,
# steps (deliver / visit / find), and a reward. No timers, ever.
extends Node
class_name RequestManager

signal request_started(request_id: String, title: String)
signal request_advanced(request_id: String, step_text: String)
signal request_completed(request_id: String, reward_text: String)

var REQUESTS: Array = _load_requests()
var active: Dictionary = {}     # request_id -> current step index
var completed: Array = []       # request ids

static func _load_requests() -> Array:
	var file := FileAccess.open("res://data/requests.json", FileAccess.READ)
	if file == null:
		push_error("Request data missing")
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if typeof(parsed) == TYPE_ARRAY else []

func definition(request_id: String) -> Dictionary:
	for entry in REQUESTS:
		if str(entry.get("id", "")) == request_id:
			return entry
	return {}

func available_for_home(home_id: String) -> Array:
	var result: Array = []
	for entry in REQUESTS:
		var rid := str(entry["id"])
		if str(entry.get("giver_home", "")) == home_id \
				and not active.has(rid) and not completed.has(rid):
			result.append(entry)
	return result

func start(request_id: String) -> bool:
	if definition(request_id).is_empty() or active.has(request_id) \
			or completed.has(request_id):
		return false
	active[request_id] = 0
	request_started.emit(request_id, str(definition(request_id).get("title", request_id)))
	return true

func current_step(request_id: String) -> Dictionary:
	if not active.has(request_id):
		return {}
	var steps: Array = definition(request_id).get("steps", [])
	var index := int(active[request_id])
	return steps[index] if index < steps.size() else {}

# Feed world events in; returns completed request ids (for rewards).
func handle_event(event: Dictionary) -> Array:
	var finished: Array = []
	for request_id in active.keys():
		var step := current_step(request_id)
		if step.is_empty() or str(step.get("type", "")) != str(event.get("type", "")):
			continue
		var matches := false
		match str(step["type"]):
			"deliver":
				matches = str(step.get("home_id", "")) == str(event.get("home_id", ""))
			"visit":
				matches = str(step.get("person_id", "")) == str(event.get("person_id", ""))
			"find":
				matches = str(step.get("place", "")) == str(event.get("place", ""))
		if not matches:
			continue
		active[request_id] = int(active[request_id]) + 1
		var steps: Array = definition(request_id).get("steps", [])
		if int(active[request_id]) >= steps.size():
			active.erase(request_id)
			completed.append(request_id)
			finished.append(request_id)
			request_completed.emit(request_id,
				str(definition(request_id).get("reward", {}).get("text", "")))
		else:
			request_advanced.emit(request_id, str(current_step(request_id).get("text", "")))
	return finished

func hud_text() -> String:
	for request_id in active.keys():
		return tr("Request: ") + str(current_step(request_id).get("text", ""))
	return ""

func journal_text() -> String:
	if active.is_empty() and completed.is_empty():
		return tr("Requests: none yet — chat to neighbours.")
	var lines: Array[String] = ["Requests:"]
	for request_id in active.keys():
		lines.append("• %s — %s" % [str(definition(request_id).get("title", request_id)),
			str(current_step(request_id).get("text", ""))])
	for request_id in completed:
		lines.append("✓ %s" % str(definition(request_id).get("title", request_id)))
	return "\n".join(lines)

func state_dict() -> Dictionary:
	return {"active": active.duplicate(), "completed": completed.duplicate()}

func load_state_dict(state: Dictionary) -> void:
	active.clear()
	var saved_active: Dictionary = state.get("active", {})
	for request_id in saved_active.keys():
		if not definition(str(request_id)).is_empty():
			active[str(request_id)] = int(saved_active[request_id])
	completed.clear()
	for request_id in state.get("completed", []):
		if not definition(str(request_id)).is_empty():
			completed.append(str(request_id))

func reset_game() -> void:
	active.clear()
	completed.clear()
