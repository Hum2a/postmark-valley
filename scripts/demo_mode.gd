# DemoMode — Days 1-2 only, then a wishlist screen (#107).
# Enabled by the "demo" export feature tag (see the Demo presets in
# export_presets.cfg), a --demo command-line flag for testing, or the
# demo/enabled project setting. The full game is untouched when off.
# ⚠️ The wishlist URL is a placeholder until the Steam page exists
# (Humza's account step) — set demo/wishlist_url in Project Settings.
extends RefCounted

const LAST_DEMO_DAY: int = 2
const PLACEHOLDER_WISHLIST_URL: String = "https://store.steampowered.com/"


static func is_demo(args: Array, has_demo_feature: bool,
		setting_enabled: bool) -> bool:
	return has_demo_feature or setting_enabled or args.has("--demo")


static func demo_finished(day: int, demo_enabled: bool) -> bool:
	# The demo ends when the Day 2 round is complete (summary shown).
	return demo_enabled and day >= LAST_DEMO_DAY


static func wishlist_url(setting_value: String) -> String:
	return setting_value if setting_value.begins_with("http") \
		else PLACEHOLDER_WISHLIST_URL


static func end_screen_text() -> String:
	return "Thanks for playing the Postmark Valley demo!\n\n" \
		+ "You've ridden the first two days of the round.\n" \
		+ "The full game brings every season, every cottage\n" \
		+ "and the whole village's stories.\n\n" \
		+ "Wishlist Postmark Valley on Steam to follow along."


static func self_test() -> Array[String]:
	var failures: Array[String] = []
	if not is_demo(["--demo"], false, false) or is_demo([], false, false):
		failures.append("demo flag detection wrong")
	if demo_finished(1, true) or not demo_finished(2, true) \
			or demo_finished(5, false):
		failures.append("demo end day logic wrong")
	if wishlist_url("") != PLACEHOLDER_WISHLIST_URL \
			or wishlist_url("https://example.com") != "https://example.com":
		failures.append("wishlist url fallback wrong")
	return failures
