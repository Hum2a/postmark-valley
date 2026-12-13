# SaveCloud — Steam Auto-Cloud readiness for saves (#97).
# Everything the game persists already lives in user:// (savegame.json,
# settings.json, achievements.json). This adds the pieces Auto-Cloud
# needs to be safe: a timestamp + version inside the save for conflict
# decisions, an atomic write (temp file + rename, so a crash mid-write
# can't corrupt the synced file), and a one-deep backup.
# The Steamworks Auto-Cloud configuration itself is a Steam-account
# step — exact values are in docs/steam-cloud.md (flagged, #93).
extends RefCounted

const GAME_VERSION: String = "0.1.0"
const SYNCED_FILES: Array[String] = [
	"savegame.json", "settings.json", "achievements.json",
]


static func stamp(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	out["saved_at_unix"] = int(Time.get_unix_time_from_system())
	out["game_version"] = GAME_VERSION
	return out


static func write_atomic(path: String, text: String) -> bool:
	var tmp_path := path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	# One-deep backup of the previous good save before replacing it.
	if FileAccess.file_exists(path):
		var previous := FileAccess.get_file_as_string(path)
		var backup := FileAccess.open(path + ".bak", FileAccess.WRITE)
		if backup:
			backup.store_string(previous)
			backup.close()
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return false
	return dir.rename(tmp_path.get_file(), path.get_file()) == OK


static func newer_save(a: Dictionary, b: Dictionary) -> Dictionary:
	# Conflict rule: the later saved_at_unix wins; ties keep `a` (local).
	return b if int(b.get("saved_at_unix", 0)) > int(a.get("saved_at_unix", 0)) else a


static func user_dir_paths() -> Dictionary:
	# Where user:// lands per OS (Godot app_userdata), for the docs and
	# for an in-game "open save folder" style affordance later.
	return {
		"Windows": "%APPDATA%/Godot/app_userdata/Postmark Valley/",
		"macOS": "~/Library/Application Support/Godot/app_userdata/Postmark Valley/",
		"Linux": "~/.local/share/godot/app_userdata/Postmark Valley/",
		"Steam Deck": "~/.local/share/godot/app_userdata/Postmark Valley/ (inside the Proton prefix if the Windows build is used)",
	}


static func self_test() -> Array[String]:
	var failures: Array[String] = []
	var stamped := stamp({"day": 3})
	if int(stamped["saved_at_unix"]) <= 0 or stamped["game_version"] != GAME_VERSION:
		failures.append("save stamp missing timestamp/version")
	var older := {"saved_at_unix": 100}
	var newer := {"saved_at_unix": 200}
	if newer_save(older, newer) != newer or newer_save(newer, older) != newer:
		failures.append("conflict rule must pick the later save")
	var probe := "user://cloud_probe.json"
	if not write_atomic(probe, "{\"v\":1}") \
			or not write_atomic(probe, "{\"v\":2}"):
		failures.append("atomic write failed")
	elif FileAccess.get_file_as_string(probe) != "{\"v\":2}" \
			or FileAccess.get_file_as_string(probe + ".bak") != "{\"v\":1}":
		failures.append("atomic write/backup contents wrong")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(probe))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(probe + ".bak"))
	return failures
