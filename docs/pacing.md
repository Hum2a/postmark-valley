# Pacing pass (#28) — 2–3 hour target

7 days, rounds ramp 3→6 stops (ROUND_RAMP), sorting mini-game optional,
10 side quests, 24 stamps, trust unlocks. Estimated: main rounds
~10–15 min/day (70–105 min), quests/stamps/chat 40–70 min, ending +
free roam open-ended. Total first completion ≈ 2–3 hours. Placeholder
story beats pending approval; re-time after Humza's playtest (MUD-2).

## Shipped first loop (Day 1)

Day 1 is three deliveries: Mabel at Rose Cottage (the story stop) plus two
rotated homes. Pick up at the post office, follow the compass and world
markers, deliver at each door, then ride back to finish the round. Delivering
to Mabel raises her trust and opens her garden gate shortcut, the first trust
unlock; chatting with residents builds trust once a day and can offer a
request. The round summary lists tomorrow's houses and starts Day 2.

PR #306 is merged on `main`, so the mail sorting mini-game introduction now
waits until Day 3 and does not block the first ride.

Resident request copy in `data/requests.json` now uses resident-specific voice
lines (matching `docs/writing-style.md` and `docs/residents.md`; placeholder
names remain pending `MUD-201`), and `ada_willow_cuttings` reports back to
Ada rather than Ivy.

The loop above is implemented and covered by the headless autotest on CI. Human
pacing on a real browser playtest (`MUD-2`) is still the open acceptance check
for `#288`: the estimates on this page are targets, not measured playtest
results.

## Reading timing from a playtest

In a debug build, pause and look for **Playtest timing (local)** in the
journal. It lists elapsed minutes and seconds for each in-game day.
Only the normal playing and free-roam states count; the title, pause,
summary, ending and cutscene states do not. Time in a playing state still
counts if the player stops moving. The clock follows the same frame time
as the save slot's existing play-time counter.

The current slot stores these counters in its usual save file. They stay
on this device and are not sent anywhere. Older saves start with an empty
per-day history; their existing total is not retroactively assigned to a day.
