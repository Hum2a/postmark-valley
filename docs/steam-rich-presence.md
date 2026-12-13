# Rich presence (#99)

Friends see e.g. **"Delivering in Winter, Day 5 (1/3 parcels)"**,
"Heading back to the post office — Day 5, Winter", or
"At the post office, planning the round" on the title screen.
Updates fire on delivery, day change, season change and summary.

Strings go through `tr()` in `scripts/rich_presence.gd`, so a future
translation file can override them.

⚠️ Steamworks step (with the App ID, #93): in Steamworks → Rich
Presence, add a localisation token `#Status` whose value is
`%status%`, so the `steam_display` key the game sets renders the
status string. Until GodotSteam is vendored this is tracked locally
and no-ops.
