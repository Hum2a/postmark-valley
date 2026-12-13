# MapScreen — hand-drawn-style village map (#65).
# Draws the river, pond, hill and lanes as simple shapes, marks every home
# (star = parcel today, tick = delivered), the post office, and you.
# Route states come from SeasonManager so the seasonal twist is legible:
# open routes are green, slow amber, blocked red with an X — never colour
# alone (the word is printed next to each route too).
extends Control

const WORLD_EXTENT: float = 56.0  # village fits in [-56, 56] on x and z

var homes: Array = []  # {id, name, position: Vector3, target: bool, delivered: bool}
var pickup_point: Vector3 = Vector3.ZERO
var player_position: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var season_name: String = "Spring"
var route_states: Dictionary = {}  # route id -> 0 open, 1 slow, 2 blocked
var colourblind_safe: bool = false


func world_to_map(pos: Vector3, rect: Rect2) -> Vector2:
	var u := clampf((pos.x + WORLD_EXTENT) / (2.0 * WORLD_EXTENT), 0.0, 1.0)
	var v := clampf((pos.z + WORLD_EXTENT) / (2.0 * WORLD_EXTENT), 0.0, 1.0)
	return rect.position + Vector2(u * rect.size.x, v * rect.size.y)


static func route_word(state: int) -> String:
	return ["open", "slow going", "BLOCKED"][clampi(state, 0, 2)]


static func route_colour(state: int, colourblind_safe: bool = false) -> Color:
	if colourblind_safe:
		# Blue / amber / dark grey with distinct shapes drawn alongside.
		return [Color(0.1, 0.45, 0.85), Color(0.95, 0.65, 0.1),
			Color(0.25, 0.25, 0.25)][clampi(state, 0, 2)]
	return [Color(0.25, 0.6, 0.3), Color(0.9, 0.6, 0.15),
		Color(0.8, 0.22, 0.2)][clampi(state, 0, 2)]


func _font() -> Font:
	return ThemeDB.fallback_font


func _text(text: String, pos: Vector2, size: int, colour: Color) -> void:
	draw_string(_font(), pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


func _draw() -> void:
	var rect := Rect2(Vector2(24, 64), size - Vector2(48, 150))
	# Parchment.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.96, 0.91, 0.79))
	draw_rect(rect, Color(0.78, 0.86, 0.62))
	draw_rect(rect, Color(0.45, 0.35, 0.22), false, 3.0)
	_text("Postmark Valley — %s" % season_name, Vector2(24, 40), 30,
		Color(0.45, 0.16, 0.14))
	# River (west) and pond (south-east), hill (north-west).
	var river_top := world_to_map(Vector3(-32, 0, -56), rect)
	var river_bottom := world_to_map(Vector3(-32, 0, 56), rect)
	draw_line(river_top, river_bottom, Color(0.35, 0.6, 0.85), 16.0)
	draw_circle(world_to_map(Vector3(24, 0, -24), rect), 34.0, Color(0.35, 0.6, 0.85))
	draw_circle(world_to_map(Vector3(-18, 0, -30), rect), 40.0, Color(0.62, 0.72, 0.5))
	_text("hill", world_to_map(Vector3(-18, 0, -30), rect) + Vector2(-14, 5), 16,
		Color(0.3, 0.4, 0.25))
	_text("pond", world_to_map(Vector3(24, 0, -24), rect) + Vector2(-18, 5), 16,
		Color(0.15, 0.3, 0.5))
	# Lanes: post office to each home, dashed feel via short segments.
	var office := world_to_map(pickup_point, rect)
	for home in homes:
		var door := world_to_map(home["position"], rect)
		draw_line(office, door, Color(0.85, 0.76, 0.55), 5.0)
	# Seasonal routes, coloured + worded.
	_draw_route(rect, Vector3(-26, 0, 6), Vector3(-38, 0, 6),
		"riverside_path", "Riverside path")
	_draw_route(rect, Vector3(17, 0, -24), Vector3(31, 0, -24),
		"pond_crossing", "Pond crossing")
	_draw_route(rect, Vector3(-18, 0, -18), Vector3(-18, 0, -42),
		"hill_path", "Hill path")
	# Homes.
	for home in homes:
		var door := world_to_map(home["position"], rect)
		draw_rect(Rect2(door - Vector2(7, 7), Vector2(14, 14)),
			Color(0.98, 0.95, 0.88))
		draw_rect(Rect2(door - Vector2(7, 7), Vector2(14, 14)),
			Color(0.45, 0.16, 0.14), false, 2.0)
		var marker := ""
		var marker_colour := Color(0.45, 0.16, 0.14)
		if home["delivered"]:
			marker = "✓"
			marker_colour = route_colour(0, colourblind_safe)
		elif home["target"]:
			marker = "★"
			marker_colour = Color(0.85, 0.55, 0.1)
		if marker != "":
			_text(marker, door + Vector2(-8, -12), 24, marker_colour)
		_text(home["name"], door + Vector2(11, 5), 15, Color(0.3, 0.24, 0.18))
	# Post office and player.
	draw_circle(office, 10.0, Color(0.72, 0.22, 0.2))
	_text("✉ Post office", office + Vector2(13, 5), 16, Color(0.45, 0.16, 0.14))
	var me := world_to_map(player_position, rect)
	var forward := Vector2(-sin(player_yaw), -cos(player_yaw))
	var tip := me + forward * 16.0
	var left := me + forward.rotated(2.5) * 11.0
	var right := me + forward.rotated(-2.5) * 11.0
	draw_colored_polygon(PackedVector2Array([tip, left, right]),
		Color(0.15, 0.3, 0.75))
	_text("you", me + Vector2(12, 14), 15, Color(0.15, 0.3, 0.75))
	# Legend.
	var legend_y := size.y - 58.0
	_text("★ parcel today    ✓ delivered    Tab / B — close map",
		Vector2(24, legend_y), 17, Color(0.35, 0.28, 0.2))
	var route_line := ""
	for route in ["riverside_path", "pond_crossing", "hill_path"]:
		route_line += "%s: %s    " % [route.replace("_", " "),
			route_word(int(route_states.get(route, 0)))]
	_text(route_line, Vector2(24, legend_y + 26), 17, Color(0.35, 0.28, 0.2))


func _draw_route(rect: Rect2, from: Vector3, to: Vector3, route: String,
		label: String) -> void:
	var state := int(route_states.get(route, 0))
	var colour := route_colour(state, colourblind_safe)
	var a := world_to_map(from, rect)
	var b := world_to_map(to, rect)
	draw_line(a, b, colour, 7.0)
	var mid := (a + b) * 0.5
	if state == 2:
		draw_line(mid + Vector2(-8, -8), mid + Vector2(8, 8), colour, 4.0)
		draw_line(mid + Vector2(-8, 8), mid + Vector2(8, -8), colour, 4.0)
	elif state == 1:
		_text("~", mid + Vector2(-5, -10), 26, colour)
	_text("%s (%s)" % [label, route_word(state)], mid + Vector2(10, 18), 14, colour)


static func self_test() -> Array[String]:
	var failures: Array[String] = []
	var screen = load("res://scripts/map_screen.gd").new()
	var rect := Rect2(Vector2.ZERO, Vector2(1120, 1120))
	if screen.world_to_map(Vector3.ZERO, rect) != Vector2(560, 560):
		failures.append("map centre does not map to village centre")
	if screen.world_to_map(Vector3(-56, 0, -56), rect) != Vector2.ZERO:
		failures.append("map corner mapping wrong")
	if route_word(2) != "BLOCKED" or route_word(1) != "slow going":
		failures.append("route words wrong")
	screen.free()
	return failures
