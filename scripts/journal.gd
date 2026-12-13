# Journal — quests, residents and the stamp album in one place (#66).
# This file is the model (plain text pages built from live game data);
# main.gd owns the panel and tab buttons. Per-resident trust and side
# quests (MUD-189 / MUD-191) slot into people_page()/quests_page() when
# they land — today trust is village-wide and quests are the daily round.
extends RefCounted

const TABS: Array[String] = ["Quests", "People", "Stamps"]


static func quests_page(day: int, season: String, objective_text: String,
		targets: Array, delivered: Dictionary, home_names: Dictionary,
		residents: Dictionary, picked_up: bool) -> String:
	var lines: Array[String] = []
	lines.append("Day %d — %s" % [day, season])
	lines.append("")
	lines.append("Now: " + objective_text)
	lines.append("")
	lines.append("Today's round:")
	for home_id in targets:
		var mark := "○"
		if delivered.get(home_id, false):
			mark = "✓"
		elif picked_up:
			mark = "★"
		lines.append("  %s %s — for %s" % [mark,
			home_names.get(home_id, home_id), residents.get(home_id, "")])
	lines.append("")
	lines.append("Side requests: none yet — villagers will ask favours")
	lines.append("once requests arrive (MUD-191).")
	return "\n".join(lines)


static func people_page(people: Dictionary, residents: Dictionary,
		trust: int, gate_open: bool) -> String:
	var lines: Array[String] = []
	lines.append("Village trust: %d" % trust)
	lines.append("Mabel's garden gate: " + ("open for you" if gate_open
		else "still closed — deliver a first parcel"))
	lines.append("")
	for person_id in people:
		lines.append("• %s" % people[person_id]["name"])
	for home_id in residents:
		lines.append("• %s (%s)" % [residents[home_id],
			home_id.replace("_", " ").capitalize()])
	lines.append("")
	lines.append("Per-resident friendship levels arrive with MUD-189;")
	lines.append("until then trust is shared by the whole village.")
	return "\n".join(lines)


static func stamps_page(stamps: Array, total_delivered: int) -> String:
	var lines: Array[String] = []
	lines.append("Stamp album — one stamp per delivery")
	lines.append("Collected: %d" % maxi(stamps.size(), total_delivered))
	lines.append("")
	if stamps.is_empty():
		lines.append("No stamps yet. Deliver a parcel and the first")
		lines.append("stamp lands here with the day and season.")
	else:
		# Newest last, like a real album; show the most recent 18.
		var shown: Array = stamps.slice(maxi(0, stamps.size() - 18))
		for stamp in shown:
			lines.append("  ✉ %s — day %d, %s" % [stamp.get("home", "?"),
				int(stamp.get("day", 0)), stamp.get("season", "?")])
	return "\n".join(lines)


static func self_test() -> Array[String]:
	var failures: Array[String] = []
	var q := quests_page(2, "Winter", "Deliver to Rose Cottage",
		["rose_cottage"], {"rose_cottage": true},
		{"rose_cottage": "Rose Cottage"}, {"rose_cottage": "Mabel"}, true)
	if not q.contains("✓ Rose Cottage"):
		failures.append("quests page missing delivered mark")
	var p := people_page({"mabel": {"name": "Mabel"}},
		{"rose_cottage": "Mabel"}, 3, true)
	if not p.contains("Village trust: 3") or not p.contains("gate: open"):
		failures.append("people page missing trust/gate")
	var s := stamps_page([{"home": "Rose Cottage", "day": 1,
		"season": "Spring"}], 1)
	if not s.contains("Rose Cottage — day 1, Spring"):
		failures.append("stamps page missing stamp")
	return failures
