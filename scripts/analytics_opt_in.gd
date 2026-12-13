# AnalyticsOptIn — opt-in crash/analytics reporting scaffold (#134).
#
# ⚠️ FLAGGED / DECISION NEEDED: #132 (Humza: analytics yes or no) and
# #133 (privacy policy) are not done. So this ships the consent machinery
# with everything OFF by default and NO network sending at all: events
# queue to a local file only, and `ENDPOINT` is empty. Nothing leaves
# the machine until Humza says yes, a privacy policy exists, and an
# endpoint is configured here.
extends Node

const ENDPOINT: String = ""  # intentionally empty — see header
const QUEUE_PATH: String = "user://analytics_queue.json"
const MAX_QUEUED: int = 200

# Exactly what would be collected, mirrored in docs/privacy-analytics.md.
const COLLECTED: Array[String] = [
	"game version", "OS name", "session length (minutes)",
	"days played", "parcels delivered", "crash log tail (on crash only)",
]
const NEVER_COLLECTED: Array[String] = [
	"name or account", "email", "IP-based location", "save contents",
	"anything typed", "other apps or files",
]

var consented: bool = false
var _queue: Array = []


func set_consent(on: bool) -> void:
	consented = on
	if not on:
		# Withdrawing consent deletes anything queued locally.
		_queue.clear()
		if FileAccess.file_exists(QUEUE_PATH):
			DirAccess.remove_absolute(
				ProjectSettings.globalize_path(QUEUE_PATH))


func record(event_name: String, data: Dictionary = {}) -> bool:
	# Returns true only if the event was queued. Off = dropped entirely.
	if not consented:
		return false
	_queue.append({"event": event_name, "data": data,
		"at_unix": int(Time.get_unix_time_from_system())})
	while _queue.size() > MAX_QUEUED:
		_queue.pop_front()
	_save_queue()
	return true


func queued_count() -> int:
	return _queue.size()


func flush() -> bool:
	# No endpoint configured => nothing is ever sent. When Humza approves
	# an endpoint, POST _queue here and clear on success.
	if ENDPOINT.is_empty() or not consented:
		return false
	return false


func _save_queue() -> void:
	var file := FileAccess.open(QUEUE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_queue))
		file.close()


static func consent_text() -> String:
	return "Share anonymous play statistics and crash reports?\n\n" \
		+ "Collected: " + ", ".join(COLLECTED) + ".\n" \
		+ "Never collected: " + ", ".join(NEVER_COLLECTED) + ".\n\n" \
		+ "Off by default. You can turn this off any time in " \
		+ "Settings → Privacy, which deletes anything queued."


func self_test() -> Array[String]:
	var failures: Array[String] = []
	var probe = load("res://scripts/analytics_opt_in.gd").new()
	if probe.consented:
		failures.append("analytics must be off by default")
	if probe.record("session_start"):
		failures.append("events must drop while consent is off")
	probe.set_consent(true)
	if not probe.record("session_start", {"version": "0.1.0"}):
		failures.append("consented event should queue locally")
	if probe.flush():
		failures.append("flush must not send without an endpoint/approval")
	probe.set_consent(false)
	if probe.queued_count() != 0:
		failures.append("withdrawing consent must clear the queue")
	if not consent_text().contains("Off by default"):
		failures.append("consent text must state the default")
	probe.free()
	return failures
