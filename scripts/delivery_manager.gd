# DeliveryManager — the vertical-slice loop.
# Pick up 3 parcels at the post office, deliver one to each cottage.
# Trust: after the FIRST delivery, the garden shortcut unlocks.
extends Node
class_name DeliveryManager

signal parcels_picked_up(count: int)
signal parcel_delivered(cottage_id: String, delivered: int, total: int)
signal all_delivered
signal trust_unlocked

const TOTAL_PARCELS: int = 3
const COTTAGE_IDS: Array[String] = ["cottage_a", "cottage_b", "cottage_c"]

var parcels_in_satchel: int = 0
var delivered: Dictionary = {}  # cottage_id -> bool
var trust: int = 0
var garden_shortcut_open: bool = false

func _ready() -> void:
	for cottage_id in COTTAGE_IDS:
		delivered[cottage_id] = false

func can_pick_up() -> bool:
	return parcels_in_satchel == 0 and delivered_count() < TOTAL_PARCELS

func pick_up_parcels() -> bool:
	if not can_pick_up():
		return false
	parcels_in_satchel = TOTAL_PARCELS - delivered_count()
	parcels_picked_up.emit(parcels_in_satchel)
	return true

func can_deliver(cottage_id: String) -> bool:
	return parcels_in_satchel > 0 and delivered.get(cottage_id, true) == false

func deliver(cottage_id: String) -> bool:
	if not can_deliver(cottage_id):
		return false
	delivered[cottage_id] = true
	parcels_in_satchel -= 1
	trust += 1
	# Open the gate before the signals fire. Listeners (the gate collider)
	# read this flag when a parcel is delivered. Setting it afterwards meant
	# the gate stayed solid even though the message said it was open.
	var opened_gate := false
	if delivered_count() == 1 and not garden_shortcut_open:
		garden_shortcut_open = true
		opened_gate = true
	parcel_delivered.emit(cottage_id, delivered_count(), TOTAL_PARCELS)
	if opened_gate:
		trust_unlocked.emit()
	if delivered_count() >= TOTAL_PARCELS:
		all_delivered.emit()
	return true

func delivered_count() -> int:
	var count: int = 0
	for cottage_id in COTTAGE_IDS:
		if delivered.get(cottage_id, false):
			count += 1
	return count

func is_round_complete() -> bool:
	return delivered_count() >= TOTAL_PARCELS

func reset_round() -> void:
	parcels_in_satchel = 0
	trust = 0
	garden_shortcut_open = false
	for cottage_id in COTTAGE_IDS:
		delivered[cottage_id] = false

func state_dict() -> Dictionary:
	return {
		"parcels_in_satchel": parcels_in_satchel,
		"delivered": delivered.duplicate(),
		"trust": trust,
		"garden_shortcut_open": garden_shortcut_open,
	}

func load_state_dict(state: Dictionary) -> void:
	parcels_in_satchel = int(state.get("parcels_in_satchel", 0))
	trust = int(state.get("trust", 0))
	garden_shortcut_open = bool(state.get("garden_shortcut_open", false))
	var saved: Dictionary = state.get("delivered", {})
	for cottage_id in COTTAGE_IDS:
		delivered[cottage_id] = bool(saved.get(cottage_id, false))
