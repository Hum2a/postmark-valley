# Steam Cloud (Auto-Cloud) setup (#97)

## What the game does
All persistent files live in one `user://` folder and are small JSON:
`savegame.json`, `settings.json`, `achievements.json`. Saves carry
`saved_at_unix` + `game_version`, are written atomically (temp + rename)
with a one-deep `savegame.json.bak`, so a crash mid-sync can't corrupt
the only copy.

## Where user:// is per OS
| OS | Path |
|---|---|
| Windows | `%APPDATA%/Godot/app_userdata/Postmark Valley/` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Postmark Valley/` |
| Linux / Steam Deck (native) | `~/.local/share/godot/app_userdata/Postmark Valley/` |
| Steam Deck (Proton/Windows build) | same Windows path inside the game's Proton prefix |

## Steamworks Auto-Cloud values (⚠️ Humza's account step)
In Steamworks → App → Steam Cloud, enable Auto-Cloud with roots:
- Windows: root `WinAppDataRoaming`, path `Godot/app_userdata/Postmark Valley`, pattern `*.json`
- macOS: root `MacAppSupport`, path `Godot/app_userdata/Postmark Valley`, pattern `*.json`
- Linux: root `LinuxXdgDataHome`, path `godot/app_userdata/Postmark Valley`, pattern `*.json`

Quota: a few hundred KB is plenty (saves are KBs); set e.g. 10 MB / 20 files.
Exclude `*.bak`/`*.tmp` by syncing only `*.json` as above.

## Conflict handling
Steam shows its own conflict dialog when local and cloud diverge; if the
player picks "wrong", the in-save `saved_at_unix` identifies the newer
round and `savegame.json.bak` holds the previous local save. Rule in
code (`SaveCloud.newer_save`): later timestamp wins, ties keep local.
