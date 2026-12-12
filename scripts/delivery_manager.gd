# DeliveryManager — daily parcel rounds.
# Five homes in the village; each day three of them get a parcel, rotating
# through the week so routes vary. Trust is permanent: the first delivery
# ever opens the garden gate, and it stays open on later days.
extends Node
class_name DeliveryManager

signal parcels_picked_up(count: int)
signal parcel_delivered(home_id: String, delivered: int, total: int)
signal all_delivered
signal trust_unlocked

const PARCELS_PER_DAY: int = 3
const HOME_IDS: Array[String] = [
	"rose_cottage", "brook_cottage", "hilltop_cottage",
	"orchard_cottage", "pond_cottage",
]
const HOME_NAMES: Dictionary = {
	"rose_cottage": "Rose Cottage",
	"brook_cottage": "Brook Cottage",
	"hilltop_cottage": "Hilltop Cottage",
	"orchard_cottage": "Orchard Cottage",
	"pond_cottage": "Pond Cottage",
}
const RESIDENTS: Dictionary = {
	"rose_cottage": "Mabel",
	"brook_cottage": "the Hartleys",
	"hilltop_cottage": "Old Tom",
	"orchard_cottage": "Priya",
	"pond_cottage": "the Wrens",
}

var parcels_in_satchel: int = 0
var delivered: Dictionary = {}  # home_id -> bool, for today's targets
var todays_targets: Array[String] = []
var trust: int = 0
var total_delivered_ever: int = 0
var garden_shortcut_open: bool = false
var picked_up_today: bool = false


func _ready() -> void:
	start_day(1)


func targets_for_day(day: int) -> Array[String]:
	# Deterministic rotation: every home gets parcels regularly, and the
	# combination changes day to day. Day 1 is the original three cottages.
	var targets: Array[String] = []
	var start := (day - 1) * 2 % HOME_IDS.size()
	for i in PARCELS_PER_DAY:
		targets.append(HOME_IDS[(start + i) % HOME_IDS.size()])
	return targets


func start_day(day: int) -> void:
	todays_targets = targets_for_day(day)
	delivered.clear()
	for home_id in todays_targets:
		delivered[home_id] = false
	parcels_in_satchel = 0
	picked_up_today = false


func can_pick_up() -> bool:
	return not picked_up_today and parcels_in_satchel == 0 and not is_round_complete()


func pick_up_parcels() -> bool:
	if not can_pick_up():
		return false
	picked_up_today = true
	parcels_in_satchel = PARCELS_PER_DAY - delivered_count()
	parcels_picked_up.emit(parcels_in_satchel)
	return true


func can_deliver(home_id: String) -> bool:
	return parcels_in_satchel > 0 and delivered.get(home_id, true) == false


func deliver(home_id: String) -> bool:
	if not can_deliver(home_id):
		return false
	delivered[home_id] = true
	parcels_in_satchel -= 1
	trust += 1
	total_delivered_ever += 1
	# Open the gate before the signals fire: listeners read this flag.
	var opened_gate := false
	if total_delivered_ever == 1 and not garden_shortcut_open:
		garden_shortcut_open = true
		opened_gate = true
	parcel_delivered.emit(home_id, delivered_count(), PARCELS_PER_DAY)
	if opened_gate:
		trust_unlocked.emit()
	if is_round_complete():
		all_delivered.emit()
	return true


func delivered_count() -> int:
	var count: int = 0
	for home_id in todays_targets:
		if delivered.get(home_id, false):
			count += 1
	return count


func remaining_targets() -> Array[String]:
	var remaining: Array[String] = []
	for home_id in todays_targets:
		if not delivered.get(home_id, false):
			remaining.append(home_id)
	return remaining


func is_round_complete() -> bool:
	return delivered_count() >= PARCELS_PER_DAY


func home_name(home_id: String) -> String:
	return HOME_NAMES.get(home_id, home_id)


func resident_name(home_id: String) -> String:
	return RESIDENTS.get(home_id, "the resident")


func reset_game() -> void:
	trust = 0
	total_delivered_ever = 0
	garden_shortcut_open = false
	start_day(1)


func state_dict() -> Dictionary:
	return {
		"parcels_in_satchel": parcels_in_satchel,
		"delivered": delivered.duplicate(),
		"todays_targets": todays_targets.duplicate(),
		"trust": trust,
		"total_delivered_ever": total_delivered_ever,
		"garden_shortcut_open": garden_shortcut_open,
		"picked_up_today": picked_up_today,
	}


func load_state_dict(state: Dictionary) -> void:
	parcels_in_satchel = int(state.get("parcels_in_satchel", 0))
	trust = int(state.get("trust", 0))
	total_delivered_ever = int(state.get("total_delivered_ever", trust))
	garden_shortcut_open = bool(state.get("garden_shortcut_open", false))
	picked_up_today = bool(state.get("picked_up_today", parcels_in_satchel > 0))
	var saved_targets: Array = state.get("todays_targets", [])
	todays_targets.clear()
	for home_id in saved_targets:
		if HOME_IDS.has(str(home_id)):
			todays_targets.append(str(home_id))
	if todays_targets.size() != PARCELS_PER_DAY:
		todays_targets = targets_for_day(1)
	var saved: Dictionary = state.get("delivered", {})
	delivered.clear()
	for home_id in todays_targets:
		delivered[home_id] = bool(saved.get(home_id, false))
