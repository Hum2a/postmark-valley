# SeasonManager — the seasons twist, proved in miniature.
# A Season enum + a RouteState table: route -> state per season.
# Exactly 3 routes change; nothing else is seasonal yet (scope guard).
extends Node
class_name SeasonManager

signal season_changed(new_season: int)

enum Season { SPRING, SUMMER, AUTUMN, WINTER }
enum RouteState { OPEN, SLOW, BLOCKED }

const SEASON_NAMES: Array[String] = ["Spring", "Summer", "Autumn", "Winter"]
# Story-week schedule as data (MUD-185): day -> season, index 0 = Day 1.
# This is Humza's MUD-183 example mapping (Spring 1-2, Summer 3-4,
# Autumn 5-6, Winter 7 — a magical year in a week). Change this one line
# when he decides; nothing else needs to move.
const DAY_SEASONS: Array[int] = [Season.SPRING, Season.SPRING, Season.SUMMER,
	Season.SUMMER, Season.AUTUMN, Season.AUTUMN, Season.WINTER]
const ROUTE_NAMES: Array[String] = ["riverside_path", "pond_crossing", "hill_path"]

var current_season: int = Season.SPRING
var route_table: Dictionary = {}

func _ready() -> void:
	# riverside_path: spring rain floods the low path (blocked), open otherwise.
	# pond_crossing: only open in winter, when the pond freezes solid.
	# hill_path: open, but icy / slow in winter.
	route_table = {
		"riverside_path": {
			Season.SPRING: RouteState.BLOCKED,
			Season.SUMMER: RouteState.OPEN,
			Season.AUTUMN: RouteState.OPEN,
			Season.WINTER: RouteState.OPEN,
		},
		"pond_crossing": {
			Season.SPRING: RouteState.BLOCKED,
			Season.SUMMER: RouteState.BLOCKED,
			Season.AUTUMN: RouteState.BLOCKED,
			Season.WINTER: RouteState.OPEN,
		},
		"hill_path": {
			Season.SPRING: RouteState.OPEN,
			Season.SUMMER: RouteState.OPEN,
			Season.AUTUMN: RouteState.OPEN,
			Season.WINTER: RouteState.SLOW,
		},
	}

func get_route_state(route: String, season: int = -1) -> int:
	if season < 0:
		season = current_season
	if not route_table.has(route):
		return RouteState.OPEN
	return route_table[route].get(season, RouteState.OPEN)

func is_route_open(route: String) -> bool:
	return get_route_state(route) != RouteState.BLOCKED

func route_speed_multiplier(route: String) -> float:
	return 0.5 if get_route_state(route) == RouteState.SLOW else 1.0

func season_name(season: int = -1) -> String:
	if season < 0:
		season = current_season
	return SEASON_NAMES[season]

func set_season(season: int) -> void:
	current_season = clampi(season, Season.SPRING, Season.WINTER)
	season_changed.emit(current_season)

func cycle_season() -> int:
	set_season((current_season + 1) % 4)
	return current_season

func describe_routes() -> String:
	var lines: Array[String] = []
	for route in ROUTE_NAMES:
		var state: int = get_route_state(route)
		var word: String = ["open", "slow", "BLOCKED"][state]
		lines.append("%s: %s" % [route, word])
	return "\n".join(lines)

func season_for_day(day: int) -> int:
	return DAY_SEASONS[clampi(day - 1, 0, DAY_SEASONS.size() - 1)]

# Called overnight between days; returns true if the season actually turned.
func apply_schedule_for_day(day: int) -> bool:
	var scheduled := season_for_day(day)
	if scheduled == current_season:
		return false
	set_season(scheduled)
	return true
