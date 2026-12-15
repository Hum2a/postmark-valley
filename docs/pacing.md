# Pacing pass (#28) — 2–3 hour target

7 days, rounds ramp 3→6 stops (ROUND_RAMP), sorting mini-game optional,
10 side quests, 24 stamps, trust unlocks. Estimated: main rounds
~10–15 min/day (70–105 min), quests/stamps/chat 40–70 min, ending +
free roam open-ended. Total first completion ≈ 2–3 hours. Placeholder
story beats pending approval; re-time after Humza's playtest (MUD-2).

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
