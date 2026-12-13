# QualityPresets — Low/Medium/High graphics scaling (#59).
# Medium matches the shipped defaults; Low targets integrated graphics
# and Steam Deck; High is for desktops that can spare it.
extends RefCounted
class_name QualityPresets

const NAMES: Array[String] = ["Low", "Medium", "High"]
const PRESETS: Dictionary = {
	"Low": {"shadow_atlas": 1024, "msaa": 0, "particle_ratio": 0.35,
		"grass": false, "glow": false, "shadow_blur": 0.8},
	"Medium": {"shadow_atlas": 2048, "msaa": 2, "particle_ratio": 0.7,
		"grass": true, "glow": true, "shadow_blur": 1.35},
	"High": {"shadow_atlas": 4096, "msaa": 4, "particle_ratio": 1.0,
		"grass": true, "glow": true, "shadow_blur": 1.8},
}
