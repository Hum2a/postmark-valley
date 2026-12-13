# UiScaling — aspect-ratio classification and safe-area maths (#72).
# The project uses canvas_items stretch with expand aspect, so the UI
# canvas grows with the window instead of letterboxing. This helper names
# the shape we're in (16:9, 16:10 Steam Deck, ultrawide, 4K) and gives
# panels a max size that always fits with a margin.
extends RefCounted

const REFERENCE: Vector2 = Vector2(1280, 720)
const CHECK_RESOLUTIONS: Array = [
	Vector2i(1920, 1080),  # 16:9
	Vector2i(1280, 800),   # 16:10 Steam Deck
	Vector2i(2560, 1080),  # ultrawide 21:9
	Vector2i(3840, 2160),  # 4K
]


static func aspect_name(size: Vector2) -> String:
	if size.y <= 0.0:
		return "unknown"
	var ratio := size.x / size.y
	if ratio >= 2.1:
		return "ultrawide"
	if ratio >= 1.72:
		return "16:9"
	if ratio >= 1.55:
		return "16:10"
	return "tall"


static func panel_max_size(viewport: Vector2, margin: float = 32.0) -> Vector2:
	# A centred panel may use the viewport minus a margin on every side,
	# and never needs to be bigger than the reference design size * 1.5.
	return Vector2(
		minf(viewport.x - margin * 2.0, REFERENCE.x * 1.5),
		minf(viewport.y - margin * 2.0, REFERENCE.y * 1.5))


static func fits(viewport: Vector2, panel: Vector2) -> bool:
	var max_size := panel_max_size(viewport)
	return panel.x <= max_size.x and panel.y <= max_size.y


static func self_test() -> Array[String]:
	var failures: Array[String] = []
	if aspect_name(Vector2(1920, 1080)) != "16:9":
		failures.append("1080p not classified 16:9")
	if aspect_name(Vector2(1280, 800)) != "16:10":
		failures.append("Deck resolution not classified 16:10")
	if aspect_name(Vector2(2560, 1080)) != "ultrawide":
		failures.append("2560x1080 not classified ultrawide")
	# The map (880x620) and journal must fit the smallest checked screen.
	if not fits(Vector2(1280, 800), Vector2(880, 620)):
		failures.append("map panel does not fit Steam Deck resolution")
	if fits(Vector2(1280, 800), Vector2(1400, 900)):
		failures.append("oversized panel reported as fitting")
	return failures
