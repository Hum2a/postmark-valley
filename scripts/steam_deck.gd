# SteamDeck — Deck detection and first-run defaults (#83).
# Valve's checklist in docs/steam-deck-checklist.md. Detection is
# best-effort: Steam sets SteamDeck=1 in the environment on Deck, and a
# 1280x800 Linux screen is Deck-shaped. Defaults only apply on first run
# (no settings file yet) so we never override a player's choices.
extends RefCounted


static func is_deck_like(env: Dictionary, screen_size: Vector2i,
		os_name: String) -> bool:
	if str(env.get("SteamDeck", "")) == "1":
		return true
	return os_name == "Linux" and screen_size == Vector2i(1280, 800)


static func recommended_defaults() -> Dictionary:
	return {
		"graphics": {
			"resolution": "1280x800",
			"window_mode": "Fullscreen",
			"vsync": "On",
			"fps_cap": 60,
			"quality": "Low",  # preset comment: Low targets Deck (#59)
		},
		"accessibility": {"text_scale": 1.15},  # readable on 7" screen
	}


static func apply_first_run_defaults(settings: Dictionary,
		env: Dictionary, screen_size: Vector2i, os_name: String) -> Dictionary:
	# Returns settings possibly seeded; untouched if not Deck-like or if
	# the player already has graphics settings.
	if settings.has("graphics"):
		return settings
	if not is_deck_like(env, screen_size, os_name):
		return settings
	var seeded := settings.duplicate(true)
	var defaults := recommended_defaults()
	for key in defaults:
		if not seeded.has(key):
			seeded[key] = defaults[key]
	return seeded


static func self_test() -> Array[String]:
	var failures: Array[String] = []
	if not is_deck_like({"SteamDeck": "1"}, Vector2i(1920, 1080), "Linux"):
		failures.append("SteamDeck env not detected")
	if not is_deck_like({}, Vector2i(1280, 800), "Linux"):
		failures.append("1280x800 Linux not Deck-like")
	if is_deck_like({}, Vector2i(1920, 1080), "Windows"):
		failures.append("desktop misdetected as Deck")
	var seeded := apply_first_run_defaults({}, {"SteamDeck": "1"},
		Vector2i(1280, 800), "Linux")
	if str(seeded.get("graphics", {}).get("quality", "")) != "Low":
		failures.append("Deck defaults not seeded on first run")
	var kept := apply_first_run_defaults({"graphics": {"quality": "High"}},
		{"SteamDeck": "1"}, Vector2i(1280, 800), "Linux")
	if str(kept["graphics"]["quality"]) != "High":
		failures.append("existing player settings were overridden")
	return failures
