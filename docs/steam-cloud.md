# Steam Cloud (Auto-Cloud) setup

This note is for Humza filling in **Steamworks → App → Steam Cloud** once the App ID exists. It does not enable Auto-Cloud itself, upload a build, or deploy anything.

The save system already keeps saves and settings in the single Godot `user://` folder. This page records the current file names and the values to enter in Steamworks. It replaces the earlier ST8 note that predated save slots.

## What the game stores

| File in `user://` | What it is |
|---|---|
| `savegame_slot1.json`, `savegame_slot2.json`, `savegame_slot3.json` | The three save slots (format v3). Each file carries the game day, season, play time and a `metadata.timestamp` used to compare saves. |
| `savegame.json` | The old single-save v2 file. Slot 1 migrates it on first open and keeps the original. |
| `settings.json` | Audio and other persistent settings. |
| `savegame_slotN.json.bak` | The previous readable copy of that slot, kept locally for recovery. Not a synced save. |
| `savegame_slotN.json.tmp` | An unfinished write. Never used as a save; do not sync it. |

The sync pattern `*.json` includes the save slots, the legacy save if present, and `settings.json`. It excludes `.bak` and `.tmp` because those end in `.bak` and `.tmp`, not `.json`.

## Where `user://` is per OS

| OS | Folder |
|---|---|
| Windows | `%APPDATA%\Godot\app_userdata\Postmark Valley\` |
| Linux / Steam Deck (native) | `~/.local/share/godot/app_userdata/Postmark Valley/` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Postmark Valley/` |
| Steam Deck (Proton/Windows build) | The Windows path above inside the game's Proton prefix |

## Steamworks Auto-Cloud values (Humza's account step)

In **Steamworks → App → Steam Cloud**, enable Auto-Cloud and add these roots:

| Platform | Root | Path | Pattern |
|---|---|---|---|
| Windows | `WinAppDataRoaming` | `Godot/app_userdata/Postmark Valley` | `*.json` |
| macOS | `MacAppSupport` | `Godot/app_userdata/Postmark Valley` | `*.json` |
| Linux / Steam Deck | `LinuxXdgDataHome` | `godot/app_userdata/Postmark Valley` | `*.json` |

Suggested quota: **10 MB and 20 files** is plenty; saves and settings are only a few KB each.

## Conflict handling

When local and cloud copies differ, Steam shows its own conflict dialog. Pick the newer slot save using the slot's `metadata.timestamp` (or the later day/progress if the timestamps are close). Keep the other PC's copy if you are unsure: each PC keeps its own `.bak` recovery file, and nothing is overwritten until a save is loaded and saved again.

The game treats a save with a version newer than its own as "update the game" rather than trying to load it, so syncing a save from a newer build will not corrupt an older install.

## Checklist for enabling it

- [ ] The Steamworks App ID exists and both Windows and Linux depots are set up (`#92`, PRJ-238).
- [ ] Add the three Auto-Cloud roots/paths above with pattern `*.json`.
- [ ] Set a quota (for example 10 MB / 20 files) and publish the Steamworks changes.
- [ ] On PC 1: start a save in slot 1, change a setting, wait for Steam to finish syncing, then exit.
- [ ] On PC 2: sign in to the same Steam account, launch the game, wait for sync, and confirm slot 1 and the setting arrive.
- [ ] Make a change on PC 2, sync, and confirm it arrives on PC 1. Then test the Steam conflict dialog once with two divergent saves.
- [ ] Tick this off only after both PCs show the same slot and settings. No secrets or tokens belong in `user://` or the repository.

## Related files

- `scripts/save_system.gd` — slot paths, v3 format, backups and migration.
- `docs/save-recovery.md` — recovery rules and limits.
- `docs/test-plan.md` — manual testing and the save-folder table.
