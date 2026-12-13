# RichPresence — "Delivering in Winter, Day 5" on the friends list (#99).
# Strings are localisation-ready: templates are looked up with tr() so a
# future translation file can override them, and the Steamworks-side
# rich-presence localisation tokens are documented in
# docs/steam-rich-presence.md. Updates fire on day/season/state change;
# without Steam (#93) this is a no-op that still tracks the string.
extends Node

var current_text: String = ""
var _steam: Node = null


func setup(steam_manager: Node) -> void:
	_steam = steam_manager


func status_text(state_name: String, season: String, day: int,
		delivered: int, total: int) -> String:
	match state_name:
		"title":
			return tr("At the post office, planning the round")
		"summary":
			return tr("Round complete — Day %d, %s") % [day, season]
		"paused":
			return tr("Paused — Day %d, %s") % [day, season]
		_:
			if delivered >= total:
				return tr("Heading back to the post office — Day %d, %s") % [day, season]
			return tr("Delivering in %s, Day %d (%d/%d parcels)") % [
				season, day, delivered, total]


func update(state_name: String, season: String, day: int,
		delivered: int, total: int) -> String:
	var text := status_text(state_name, season, day, delivered, total)
	if text == current_text:
		return text
	current_text = text
	if _steam:
		# "status" is the plain string; steam_display token setup for
		# localised display is a Steamworks step (see docs).
		_steam.set_rich_presence("status", text)
		_steam.set_rich_presence("steam_display", "#Status")
	return text


func clear() -> void:
	current_text = ""
	if _steam:
		_steam.clear_rich_presence()


func self_test() -> Array[String]:
	var failures: Array[String] = []
	var probe = load("res://scripts/rich_presence.gd").new()
	var text: String = probe.status_text("playing", "Winter", 5, 1, 3)
	if text != "Delivering in Winter, Day 5 (1/3 parcels)":
		failures.append("rich presence string wrong: " + text)
	if not probe.status_text("playing", "Spring", 1, 3, 3).contains("Heading back"):
		failures.append("round-complete presence wrong")
	probe.update("playing", "Winter", 5, 1, 3)
	if probe.current_text != text:
		failures.append("presence update not tracked offline")
	probe.free()
	return failures
