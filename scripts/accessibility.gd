# Accessibility options (#69): text size, colour-blind-safe markers,
# reduce motion, subtitles, and hold-or-toggle pedalling.
# Defaults are the current game feel; everything is opt-in and persisted
# under settings["accessibility"] by main.gd.
extends RefCounted

const TEXT_SCALES: Array = [1.0, 1.15, 1.3]
const TEXT_SCALE_NAMES: Array[String] = ["Standard", "Large", "Extra large"]


static func defaults() -> Dictionary:
	return {
		"text_scale": 1.0,
		"colourblind_safe": false,
		"reduce_motion": false,
		"subtitles": true,  # dialogue is text already; captions for sounds
		"pedal_toggle": false,  # false = hold to pedal (current feel)
	}


static func merged(saved: Variant) -> Dictionary:
	var out := defaults()
	if typeof(saved) == TYPE_DICTIONARY:
		for key in out:
			if saved.has(key):
				out[key] = saved[key]
	out["text_scale"] = clampf(float(out["text_scale"]), 1.0, 1.3)
	return out


static func marker_description(colourblind_safe: bool) -> String:
	# Markers never rely on colour alone: shape + word carry the meaning.
	if colourblind_safe:
		return "blue open / amber slow (~) / grey blocked (X), always labelled"
	return "green open / amber slow (~) / red blocked (X), always labelled"


static func self_test() -> Array[String]:
	var failures: Array[String] = []
	var d := defaults()
	if d["reduce_motion"] or d["colourblind_safe"] or d["pedal_toggle"]:
		failures.append("accessibility defaults must preserve current feel")
	var m := merged({"text_scale": 9.0, "reduce_motion": true, "junk": 1})
	if float(m["text_scale"]) != 1.3 or not m["reduce_motion"] or m.has("junk"):
		failures.append("merged accessibility settings not sanitised")
	if not marker_description(true).contains("labelled"):
		failures.append("marker description missing shape/word note")
	return failures
