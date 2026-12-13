# Achievements & stats (#95). Definitions live here; unlocking is local
# first (persisted to user://achievements.json) and mirrored to Steam
# through SteamManager when available. Offline unlocks queue in
# `pending_sync` and flush when Steam becomes ready, so nothing is lost.
# NOTE: #94 (the designed 15-25 list) is not in this stack; these 18 are
# built from events the game already emits and can be renamed in
# Steamworks later — api_name is the stable key.
extends Node

signal unlocked(api_name: String, display_name: String)

const SAVE_PATH: String = "user://achievements.json"

const DEFINITIONS: Array = [
	{"id": "FIRST_DELIVERY", "name": "First Post", "desc": "Deliver your first parcel"},
	{"id": "DELIVERIES_10", "name": "Regular Round", "desc": "Deliver 10 parcels"},
	{"id": "DELIVERIES_50", "name": "Village Fixture", "desc": "Deliver 50 parcels"},
	{"id": "DELIVERIES_100", "name": "Postmark Legend", "desc": "Deliver 100 parcels"},
	{"id": "FIRST_ROUND", "name": "Round Complete", "desc": "Finish a full day's round"},
	{"id": "ROUNDS_7", "name": "A Week of Post", "desc": "Finish 7 rounds"},
	{"id": "DAY_7", "name": "Settling In", "desc": "Reach day 7"},
	{"id": "GATE_OPEN", "name": "Garden Gate", "desc": "Earn Mabel's trust and open the shortcut"},
	{"id": "TRUST_25", "name": "Trusted Postie", "desc": "Reach 25 village trust"},
	{"id": "BELL_25", "name": "Ding Ding", "desc": "Ring the bell 25 times"},
	{"id": "SEASON_SPRING", "name": "Spring Rounds", "desc": "Deliver a parcel in spring"},
	{"id": "SEASON_SUMMER", "name": "Summer Rounds", "desc": "Deliver a parcel in summer"},
	{"id": "SEASON_AUTUMN", "name": "Autumn Rounds", "desc": "Deliver a parcel in autumn"},
	{"id": "SEASON_WINTER", "name": "Winter Rounds", "desc": "Deliver a parcel in winter"},
	{"id": "ALL_SEASONS", "name": "Four Seasons Postie", "desc": "Deliver in every season"},
	{"id": "NIGHT_OWL", "name": "Lamplight Post", "desc": "Deliver after 18:00"},
	{"id": "PHOTOGRAPHER", "name": "Postcard", "desc": "Take a photo in photo mode"},
	{"id": "MAP_READER", "name": "Knows the Lanes", "desc": "Open the map and journal"},
]

var stats: Dictionary = {
	"total_deliveries": 0, "rounds_completed": 0, "bell_rings": 0,
	"highest_day": 1, "seasons_delivered": [],
}
var unlocked_ids: Array = []
var pending_sync: Array = []
var _steam: Node = null
var _persist: bool = true


func setup(steam_manager: Node) -> void:
	_steam = steam_manager
	load_state()
	if _steam and _steam.has_signal("steam_ready"):
		_steam.steam_ready.connect(flush_pending)
	flush_pending()


func definition(api_name: String) -> Dictionary:
	for entry in DEFINITIONS:
		if entry["id"] == api_name:
			return entry
	return {}


func unlock(api_name: String) -> bool:
	if unlocked_ids.has(api_name) or definition(api_name).is_empty():
		return false
	unlocked_ids.append(api_name)
	if not (_steam and _steam.set_achievement(api_name)):
		if not pending_sync.has(api_name):
			pending_sync.append(api_name)
	save_state()
	unlocked.emit(api_name, definition(api_name)["name"])
	return true


func flush_pending() -> void:
	if _steam == null or not _steam.is_available():
		return
	var remaining: Array = []
	for api_name in pending_sync:
		if not _steam.set_achievement(api_name):
			remaining.append(api_name)
	pending_sync = remaining
	_sync_stats()
	save_state()


func _sync_stats() -> void:
	if _steam == null:
		return
	_steam.set_stat_int("total_deliveries", int(stats["total_deliveries"]))
	_steam.set_stat_int("rounds_completed", int(stats["rounds_completed"]))
	_steam.set_stat_int("bell_rings", int(stats["bell_rings"]))
	_steam.store_stats()


func record_delivery(season_index: int, hour: float, trust: int) -> void:
	stats["total_deliveries"] = int(stats["total_deliveries"]) + 1
	var seasons: Array = stats["seasons_delivered"]
	if not seasons.has(season_index):
		seasons.append(season_index)
		stats["seasons_delivered"] = seasons
	unlock("FIRST_DELIVERY")
	if int(stats["total_deliveries"]) >= 10:
		unlock("DELIVERIES_10")
	if int(stats["total_deliveries"]) >= 50:
		unlock("DELIVERIES_50")
	if int(stats["total_deliveries"]) >= 100:
		unlock("DELIVERIES_100")
	unlock(["SEASON_SPRING", "SEASON_SUMMER", "SEASON_AUTUMN",
		"SEASON_WINTER"][clampi(season_index, 0, 3)])
	if seasons.size() >= 4:
		unlock("ALL_SEASONS")
	if hour >= 18.0:
		unlock("NIGHT_OWL")
	if trust >= 25:
		unlock("TRUST_25")
	_sync_stats()
	save_state()


func record_round_complete(day: int) -> void:
	stats["rounds_completed"] = int(stats["rounds_completed"]) + 1
	stats["highest_day"] = maxi(int(stats["highest_day"]), day)
	unlock("FIRST_ROUND")
	if int(stats["rounds_completed"]) >= 7:
		unlock("ROUNDS_7")
	if day >= 7:
		unlock("DAY_7")
	_sync_stats()
	save_state()


func record_bell() -> void:
	stats["bell_rings"] = int(stats["bell_rings"]) + 1
	if int(stats["bell_rings"]) >= 25:
		unlock("BELL_25")
	save_state()


func save_state() -> void:
	if not _persist:
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({
			"stats": stats, "unlocked": unlocked_ids,
			"pending_sync": pending_sync}))
		file.close()


func load_state() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	if typeof(parsed.get("stats", null)) == TYPE_DICTIONARY:
		for key in stats:
			if parsed["stats"].has(key):
				stats[key] = parsed["stats"][key]
	unlocked_ids = parsed.get("unlocked", [])
	pending_sync = parsed.get("pending_sync", [])


func self_test() -> Array[String]:
	var failures: Array[String] = []
	if DEFINITIONS.size() < 15 or DEFINITIONS.size() > 25:
		failures.append("achievement count outside 15-25")
	var ids: Array = []
	for entry in DEFINITIONS:
		if ids.has(entry["id"]):
			failures.append("duplicate achievement id " + entry["id"])
		ids.append(entry["id"])
	# Unlock logic on a throwaway instance (no save pollution).
	var probe = load("res://scripts/achievements.gd").new()
	probe._persist = false
	probe.record_delivery(3, 19.0, 1)
	for expected in ["FIRST_DELIVERY", "SEASON_WINTER", "NIGHT_OWL"]:
		if not probe.unlocked_ids.has(expected):
			failures.append("expected unlock missing: " + expected)
	if probe.pending_sync.is_empty():
		failures.append("offline unlocks must queue for Steam sync")
	probe.free()
	return failures
