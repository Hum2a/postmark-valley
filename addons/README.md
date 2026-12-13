# addons/

## GodotSteam (not yet vendored — flagged for Humza)

`scripts/steam_manager.gd` already talks to GodotSteam's `Steam`
singleton when present and no-ops when it isn't (#93). To switch it on:

1. Download the **GDExtension** build of GodotSteam matching Godot
   4.7.2 (not the precompiled editor) from the GodotSteam releases page.
2. Unzip it so this folder contains `addons/godotsteam/` with its
   `.gdextension` file and platform libraries.
3. For local testing, put a `steam_appid.txt` containing `480`
   (Valve's Spacewar test app) next to the executable / project root.
   It is gitignored on purpose: **never ship it with the real App ID
   workflow** — Steam provides the ID when launched through Steam.
4. When the real App ID exists (Steamworks account step), set
   `steam/app_id` in Project Settings and remove any local
   `steam_appid.txt` from release builds.
5. Re-run `./build.sh test`, then test with Steam running: achievements
   (#95), rich presence (#99) and overlay pause (#101) light up through
   the same wrapper with no game-code changes.

Until then the game runs fully without Steam, including the web build.
