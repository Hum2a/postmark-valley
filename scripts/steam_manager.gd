# SteamManager — optional Steam integration, no-op without Steam (#93).
#
# CODE-PREP / FLAGGED: the GodotSteam GDExtension binary itself is NOT
# vendored in this PR. Dropping it into addons/godotsteam/ (see
# addons/README.md) plus a real Steam App ID are Humza/Steam-account
# steps. Until then every method here is a safe no-op and the game runs
# exactly as before — which is also the required behaviour for the web
# build and for players who launch outside Steam.
#
# When the plugin is present it registers an Engine singleton named
# "Steam"; this wrapper is the only place game code talks to it, so
# achievements (#95), rich presence (#99) and overlay pause (#101) all
# degrade gracefully offline.
extends Node

signal overlay_toggled(open: bool)
signal steam_ready

const DEV_APP_ID: int = 480  # Valve's Spacewar test app, dev only

var available: bool = false
var app_id: int = 0
var _steam: Object = null


func _ready() -> void:
	initialise()


func initialise() -> bool:
	# Project setting steam/app_id wins; 0/absent means dev test app.
	app_id = int(ProjectSettings.get_setting("steam/app_id", 0))
	if app_id <= 0:
		app_id = DEV_APP_ID
	if not Engine.has_singleton("Steam"):
		available = false
		return false
	_steam = Engine.get_singleton("Steam")
	# GodotSteam: steamInitEx(app_id, embed_callbacks) in recent versions,
	# steamInit() in older ones. Try both, never crash without Steam.
	var ok := false
	if _steam.has_method("steamInitEx"):
		var result: Variant = _steam.call("steamInitEx", app_id, true)
		ok = bool(result.get("status", 0) == 0) if typeof(result) == TYPE_DICTIONARY else bool(result)
	elif _steam.has_method("steamInit"):
		ok = bool(_steam.call("steamInit"))
	available = ok
	if available:
		if _steam.has_signal("overlay_toggled"):
			_steam.connect("overlay_toggled",
				func(open: bool) -> void: overlay_toggled.emit(open))
		steam_ready.emit()
	return available


func _process(_delta: float) -> void:
	if available and _steam and _steam.has_method("run_callbacks"):
		_steam.call("run_callbacks")


func is_available() -> bool:
	return available


func set_achievement(api_name: String) -> bool:
	if not available or not _steam.has_method("setAchievement"):
		return false
	return bool(_steam.call("setAchievement", api_name))


func clear_achievement(api_name: String) -> bool:
	if not available or not _steam.has_method("clearAchievement"):
		return false
	return bool(_steam.call("clearAchievement", api_name))


func set_stat_int(api_name: String, value: int) -> bool:
	if not available or not _steam.has_method("setStatInt"):
		return false
	return bool(_steam.call("setStatInt", api_name, value))


func store_stats() -> bool:
	if not available or not _steam.has_method("storeStats"):
		return false
	return bool(_steam.call("storeStats"))


func set_rich_presence(key: String, value: String) -> bool:
	if not available or not _steam.has_method("setRichPresence"):
		return false
	return bool(_steam.call("setRichPresence", key, value))


func clear_rich_presence() -> bool:
	if not available or not _steam.has_method("clearRichPresence"):
		return false
	return bool(_steam.call("clearRichPresence"))


func self_test() -> Array[String]:
	var failures: Array[String] = []
	# In CI/headless there is no Steam: everything must no-op safely.
	if not Engine.has_singleton("Steam"):
		if available:
			failures.append("Steam reported available without the plugin")
		if set_achievement("TEST") or set_stat_int("TEST", 1) \
				or set_rich_presence("status", "test") or store_stats():
			failures.append("Steam calls must no-op (return false) offline")
	if app_id <= 0:
		failures.append("app id not resolved (dev fallback 480 expected)")
	return failures
