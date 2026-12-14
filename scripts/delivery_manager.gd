# DeliveryManager — daily parcel rounds.
# Homes/residents live in data/residents/*.json (resident_data.gd).
# Five homes in the village; each day three of them get a parcel, rotating
# through the week so routes vary. Trust is permanent: the first delivery
# ever opens the garden gate, and it stays open on later days.
extends Node
class_name DeliveryManager

signal parcels_picked_up(count: int)
signal parcel_delivered(home_id: String, delivered: int, total: int)
signal all_delivered
signal trust_unlocked
signal unlock_gained(unlock_id: String, description: String)

const PARCELS_PER_DAY: int = 3  # Day 1 size; see ROUND_RAMP
# Round generator v2 (MUD-188): stops per day, gentle ramp over the week.
# Ready for 12-15 addresses: count is capped by how many homes exist.
const ROUND_RAMP: Array[int] = [3, 3, 4, 4, 5, 5, 6]
const ResidentDataScript := preload("res://scripts/resident_data.gd")

# Loaded from data files, kept under the old names so callers don't change.
var HOME_IDS: Array[String] = ResidentDataScript.home_ids()
var HOME_NAMES: Dictionary = ResidentDataScript.home_names()
var RESIDENTS: Dictionary = ResidentDataScript.resident_names()

var parcels_in_satchel: int = 0
var delivered: Dictionary = {}  # home_id -> bool, for today's targets
var todays_targets: Array[String] = []
var trust: int = 0  # village total, kept for HUD/summary compatibility
# Per-resident trust (MUD-189): home_id -> level. Hearts, never a grind.
var trust_by_home: Dictionary = {}
var chatted_today: Dictionary = {}  # home_id -> bool, resets each day
signal trust_gained(home_id: String, level: int, source: String)

func trust_for(home_id: String) -> int:
	return int(trust_by_home.get(home_id, 0))

func trust_hearts(home_id: String) -> String:
	var level := mini(trust_for(home_id), 5)
	return "♥".repeat(level) + "♡".repeat(5 - level)

func gain_trust(home_id: String, amount: int = 1, source: String = "delivery") -> int:
	if home_id == "" or amount <= 0:
		return trust_for(home_id)
	if source == "chat":
		if chatted_today.get(home_id, false):
			return trust_for(home_id)  # chatting counts once a day
		chatted_today[home_id] = true
	trust_by_home[home_id] = trust_for(home_id) + amount
	trust += amount
	evaluate_unlocks()
	trust_gained.emit(home_id, trust_for(home_id), source)
	return trust_for(home_id)

# Trust unlocks table (MUD-190): data/unlocks.json, generalising the gate.
var UNLOCKS: Array = _load_unlocks()
var unlocked: Dictionary = {}  # unlock id -> bool
var last_unlock_text: String = ""

static func _load_unlocks() -> Array:
	var file := FileAccess.open("res://data/unlocks.json", FileAccess.READ)
	if file == null:
		push_error("Unlock data missing")
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if typeof(parsed) == TYPE_ARRAY else []

func has_unlock(unlock_id: String) -> bool:
	return bool(unlocked.get(unlock_id, false))

func evaluate_unlocks() -> Array:
	var newly: Array = []
	for entry in UNLOCKS:
		var unlock_id := str(entry.get("id", ""))
		if unlock_id == "" or has_unlock(unlock_id):
			continue
		if trust_for(str(entry.get("home_id", ""))) >= int(entry.get("level", 999)):
			unlocked[unlock_id] = true
			last_unlock_text = str(entry.get("description", unlock_id))
			newly.append(unlock_id)
			if str(entry.get("effect", "")) == "garden_shortcut":
				garden_shortcut_open = true
				trust_unlocked.emit()
			unlock_gained.emit(unlock_id, last_unlock_text)
	return newly


func journal_text() -> String:
	var lines: Array[String] = [tr("Village journal — trust")]
	for home_id in HOME_IDS:
		lines.append("%s (%s): %s" % [resident_name(home_id), home_name(home_id),
			trust_hearts(home_id)])
	for entry in UNLOCKS:
		lines.append("%s %s" % ["★" if has_unlock(str(entry["id"])) else "☆",
			str(entry.get("description", entry["id"]))])
	return "\n".join(lines)
var total_delivered_ever: int = 0
var garden_shortcut_open: bool = false
var picked_up_today: bool = false
# Mail types (MUD-186), loaded from data/mail_types.json.
var MAIL_TYPES: Dictionary = _load_mail_types()
var todays_mail: Dictionary = {}  # home_id -> mail type id
var current_day: int = 1

static func _load_mail_types() -> Dictionary:
	var file := FileAccess.open("res://data/mail_types.json", FileAccess.READ)
	if file == null:
		push_error("Mail type data missing")
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}

func mail_type_for(home_id: String) -> String:
	return str(todays_mail.get(home_id, "parcel"))

func mail_display(home_id: String) -> String:
	var info: Dictionary = MAIL_TYPES.get(mail_type_for(home_id), {})
	return "%s %s" % [str(info.get("icon", "▦")), str(info.get("display_name", tr("Parcel")))]

func mail_types_today() -> Array:
	var types: Array = []
	for home_id in todays_targets:
		if not types.has(mail_type_for(home_id)):
			types.append(mail_type_for(home_id))
	return types

# What's physically in the satchel right now (picked up, not yet delivered).
func satchel_mail() -> Array:
	var items: Array = []
	if not picked_up_today:
		return items
	for home_id in todays_targets:
		if not delivered.get(home_id, false):
			items.append({"home_id": home_id, "type": mail_type_for(home_id)})
	return items

func satchel_summary() -> String:
	var items := satchel_mail()
	if items.is_empty():
		return tr("Satchel empty")
	var parts: Array[String] = []
	for item in items:
		parts.append(mail_display(item["home_id"]))
	return tr("Satchel: ") + ", ".join(parts)

# Bulky mail slows the bike a touch; fragile only wobbles, never breaks.
func mail_speed_multiplier() -> float:
	var mult := 1.0
	for item in satchel_mail():
		var info: Dictionary = MAIL_TYPES.get(item["type"], {})
		mult = minf(mult, float(info.get("speed_multiplier", 1.0)))
	return mult

func satchel_wobble() -> float:
	var wobble := 0.0
	for item in satchel_mail():
		var info: Dictionary = MAIL_TYPES.get(item["type"], {})
		wobble = maxf(wobble, float(info.get("wobble", 0.0)))
	return wobble


func _ready() -> void:
	start_day(1)


func round_size_for_day(day: int) -> int:
	var ramped := ROUND_RAMP[clampi(day - 1, 0, ROUND_RAMP.size() - 1)]
	return mini(ramped, HOME_IDS.size())


func story_targets_for_day(day: int) -> Array[String]:
	var story: Array[String] = []
	for entry in ResidentDataScript.all():
		if entry.get("story_days", []).has(day) or entry.get("story_days", []).has(float(day)):
			story.append(str(entry["home_id"]))
	return story


func targets_for_day(day: int) -> Array[String]:
	# Deterministic per day (same day = same round): story stops first,
	# then a strided rotation through all residents for variety.
	var count := round_size_for_day(day)
	var targets: Array[String] = []
	for home_id in story_targets_for_day(day):
		if targets.size() < count and not targets.has(home_id):
			targets.append(home_id)
	var start := (day - 1) * 2 % maxi(1, HOME_IDS.size())
	var stride := maxi(1, HOME_IDS.size() / maxi(1, count))
	var i := 0
	while targets.size() < count and i < HOME_IDS.size() * 2:
		var home_id := HOME_IDS[(start + i * stride) % HOME_IDS.size()]
		if not targets.has(home_id):
			targets.append(home_id)
		i += 1
	return targets


func parcels_total() -> int:
	return todays_targets.size()


func estimated_round_minutes(day: int) -> int:
	# Rough pacing target: ~8 minutes early week, ~15 by the final day.
	return 2 + round_size_for_day(day) * 2


func start_day(day: int) -> void:
	current_day = day
	todays_targets = targets_for_day(day)
	todays_mail.clear()
	var cycle: Array[String] = ["letter", "parcel", "fragile", "bulky", "story"]
	for i in todays_targets.size():
		# Final day always carries a story letter to the first stop.
		if day >= 7 and i == 0:
			todays_mail[todays_targets[i]] = "story"
		else:
			todays_mail[todays_targets[i]] = cycle[(day - 1 + i) % cycle.size()]
	delivered.clear()
	for home_id in todays_targets:
		delivered[home_id] = false
	parcels_in_satchel = 0
	picked_up_today = false
	chatted_today.clear()


func can_pick_up() -> bool:
	return not picked_up_today and parcels_in_satchel == 0 and not is_round_complete()


func pick_up_parcels() -> bool:
	if not can_pick_up():
		return false
	picked_up_today = true
	parcels_in_satchel = parcels_total() - delivered_count()
	parcels_picked_up.emit(parcels_in_satchel)
	return true


func can_deliver(home_id: String) -> bool:
	return parcels_in_satchel > 0 and delivered.get(home_id, true) == false


func deliver(home_id: String) -> bool:
	if not can_deliver(home_id):
		return false
	delivered[home_id] = true
	parcels_in_satchel -= 1
	gain_trust(home_id, 1, "delivery")
	total_delivered_ever += 1
	# Unlocks (incl. the garden gate) were evaluated in gain_trust above,
	# before these signals fire: listeners read the flags.
	parcel_delivered.emit(home_id, delivered_count(), parcels_total())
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
	return parcels_total() > 0 and delivered_count() >= parcels_total()


func home_name(home_id: String) -> String:
	return HOME_NAMES.get(home_id, home_id)


func resident_name(home_id: String) -> String:
	return RESIDENTS.get(home_id, tr("the resident"))


func reset_game() -> void:
	trust = 0
	trust_by_home.clear()
	chatted_today.clear()
	unlocked.clear()
	last_unlock_text = ""
	total_delivered_ever = 0
	garden_shortcut_open = false
	start_day(1)


func state_dict() -> Dictionary:
	return {
		"parcels_in_satchel": parcels_in_satchel,
		"delivered": delivered.duplicate(),
		"todays_targets": todays_targets.duplicate(),
		"trust": trust,
		"trust_by_home": trust_by_home.duplicate(),
		"total_delivered_ever": total_delivered_ever,
		"garden_shortcut_open": garden_shortcut_open,
		"unlocked": unlocked.duplicate(),
		"picked_up_today": picked_up_today,
		"todays_mail": todays_mail.duplicate(),
		"current_day": current_day,
	}


func load_state_dict(state: Dictionary) -> void:
	parcels_in_satchel = int(state.get("parcels_in_satchel", 0))
	trust = int(state.get("trust", 0))
	trust_by_home.clear()
	var saved_trust: Dictionary = state.get("trust_by_home", {})
	for home_id in saved_trust.keys():
		if HOME_IDS.has(str(home_id)):
			trust_by_home[str(home_id)] = int(saved_trust[home_id])
	if trust_by_home.is_empty() and trust > 0:
		# Old save with only a village total: share it round the homes.
		for i in trust:
			var home_id: String = HOME_IDS[i % HOME_IDS.size()]
			trust_by_home[home_id] = trust_for(home_id) + 1
	total_delivered_ever = int(state.get("total_delivered_ever", trust))
	garden_shortcut_open = bool(state.get("garden_shortcut_open", false))
	unlocked.clear()
	var saved_unlocked: Dictionary = state.get("unlocked", {})
	for unlock_id in saved_unlocked.keys():
		unlocked[str(unlock_id)] = bool(saved_unlocked[unlock_id])
	if garden_shortcut_open:
		unlocked["garden_gate"] = true  # legacy save compatibility
	evaluate_unlocks()
	if has_unlock("garden_gate"):
		garden_shortcut_open = true
	picked_up_today = bool(state.get("picked_up_today", parcels_in_satchel > 0))
	var saved_targets: Array = state.get("todays_targets", [])
	todays_targets.clear()
	for home_id in saved_targets:
		if HOME_IDS.has(str(home_id)):
			todays_targets.append(str(home_id))
	if todays_targets.is_empty():
		todays_targets = targets_for_day(current_day)
	current_day = int(state.get("current_day", current_day))
	var saved_mail: Dictionary = state.get("todays_mail", {})
	todays_mail.clear()
	for home_id in todays_targets:
		var t := str(saved_mail.get(home_id, "parcel"))
		todays_mail[home_id] = t if MAIL_TYPES.has(t) else "parcel"
	var saved: Dictionary = state.get("delivered", {})
	delivered.clear()
	for home_id in todays_targets:
		delivered[home_id] = bool(saved.get(home_id, false))
