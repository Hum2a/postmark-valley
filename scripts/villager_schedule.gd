# VillagerSchedule — where people are by time of day (MUD-193).
# Timetables live in each resident's data file ("schedule": [{from_hour,
# place}]); this maps place names to village positions and answers
# "where is X at hour H" for dialogue and quests.
extends RefCounted
class_name VillagerSchedule

const ResidentDataScript := preload("res://scripts/resident_data.gd")

const PLACES: Dictionary = {
	"green": Vector3(0, 0, 2),
	"shop": Vector3(-11.5, 0, -1.5),
	"post_office": Vector3(0, 0, -10),
	"fields": Vector3(20.5, 0, -11),
	"pond": Vector3(19, 0, -18),
	"bridge": Vector3(-26, 0, 18),
}
const PLACE_NAMES: Dictionary = {
	"green": "the village green", "shop": "the village shop",
	"post_office": "the post office", "fields": "the fields",
	"pond": "Mill Pond", "bridge": "Brook Bridge", "home": "home",
}

static func schedule_for(person_id: String) -> Array:
	var home_id := ResidentDataScript.home_for_person(person_id)
	var entry := ResidentDataScript.entry_for_home(home_id)
	return entry.get("schedule", [])

static func place_for(person_id: String, hour: float) -> String:
	var place := "home"
	for slot in schedule_for(person_id):
		if hour >= float(slot.get("from_hour", 0)):
			place = str(slot.get("place", "home"))
	return place

static func place_name(place: String) -> String:
	return str(PLACE_NAMES.get(place, place))

# home_position is the villager's own spot, used for the "home" place and
# as a gentle per-person offset so people don't stack on one point.
static func position_for(person_id: String, hour: float, home_position: Vector3) -> Vector3:
	var place := place_for(person_id, hour)
	if place == "home" or not PLACES.has(place):
		return home_position
	var base: Vector3 = PLACES[place]
	var offset := Vector3(float(person_id.hash() % 5) - 2.0, 0,
		float(person_id.hash() % 3) - 1.0)
	return base + offset
