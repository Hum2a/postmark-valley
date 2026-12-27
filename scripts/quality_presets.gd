# QualityPresets — Low/Medium/High graphics scaling (#59, restored #330).
# Medium matches the current shipped defaults exactly (Compatibility
# renderer, MSAA off, 2048 shadow atlas, 110 m shadow distance, glow on),
# so picking it changes nothing. Low trades render scale, shadow reach,
# particles, grass and glow for weaker GPUs; High spends on shadow
# resolution, MSAA and softer shadows. Values are applied at runtime by
# apply_quality() in scripts/main.gd; see docs/quality-presets.md.
extends RefCounted
class_name QualityPresets

const NAMES: Array[String] = ["Low", "Medium", "High"]
const DEFAULT_NAME: String = "Medium"
const PRESETS: Dictionary = {
	"Low": {"shadow_atlas": 1024, "msaa": 0, "render_scale": 0.75,
		"particle_ratio": 0.35, "grass": false, "glow": false,
		"shadow_blur": 0.8, "shadow_distance": 70.0},
	"Medium": {"shadow_atlas": 2048, "msaa": 0, "render_scale": 1.0,
		"particle_ratio": 1.0, "grass": true, "glow": true,
		"shadow_blur": 1.35, "shadow_distance": 110.0},
	"High": {"shadow_atlas": 4096, "msaa": 4, "render_scale": 1.0,
		"particle_ratio": 1.0, "grass": true, "glow": true,
		"shadow_blur": 1.8, "shadow_distance": 110.0},
}


static func normalized(preset_name: String) -> String:
	# Anything unrecognised (old/corrupt settings, a typo'd benchmark
	# flag) falls back to Medium, the shipped defaults.
	return preset_name if PRESETS.has(preset_name) else DEFAULT_NAME


static func preset_for(preset_name: String) -> Dictionary:
	return PRESETS[normalized(preset_name)]
