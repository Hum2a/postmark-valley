# LogCapture — file logging, rotation, "open logs folder" (#130).
# Godot's built-in file logging is enabled in project.godot
# ([debug] file_logging, max 5 rotated files under user://logs/).
# This helper owns the version banner printed at startup (so every log
# says which build produced it) and the folder-opening affordance.
extends RefCounted

const LOG_DIR: String = "user://logs"
const MAX_LOG_FILES: int = 5


static func version_banner(game_version: String) -> String:
	return "Postmark Valley v%s | Godot %s | %s | renderer: %s" % [
		game_version,
		Engine.get_version_info()["string"],
		OS.get_name(),
		RenderingServer.get_current_rendering_method(),
	]


static func log_dir_absolute() -> String:
	return ProjectSettings.globalize_path(LOG_DIR)


static func open_logs_folder() -> bool:
	DirAccess.make_dir_recursive_absolute(log_dir_absolute())
	return OS.shell_open(log_dir_absolute()) == OK


static func log_files() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(LOG_DIR)
	if dir:
		for file_name in dir.get_files():
			if file_name.ends_with(".log"):
				out.append(file_name)
	out.sort()
	return out


static func self_test(game_version: String) -> Array[String]:
	var failures: Array[String] = []
	var banner := version_banner(game_version)
	if not banner.contains("Postmark Valley v" + game_version) \
			or not banner.contains("Godot"):
		failures.append("version banner incomplete: " + banner)
	if not bool(ProjectSettings.get_setting(
			"debug/file_logging/enable_file_logging", false)):
		failures.append("file logging not enabled in project settings")
	if int(ProjectSettings.get_setting(
			"debug/file_logging/max_log_files", 0)) != MAX_LOG_FILES:
		failures.append("log rotation count not set to %d" % MAX_LOG_FILES)
	return failures
