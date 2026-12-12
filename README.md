# Postmark Valley

A cosy low-poly 3D village postman game — delivery rounds on a bike, with
seasons changing the routes. Solo project, single-player, built in
**Godot 4.7.2** (Standard build, GDScript). Everything in the village is
original procedural geometry and synthesised sound — no downloaded assets.

You're the new postman in a small valley village. Each day: pick up the
parcels at the post office, ride your round, deliver to the cottages, and
come back for the day summary. Tomorrow brings different houses — and every
few days the season turns, flooding paths, freezing the pond, and making
the hill treacherous.

## How to play

| Key | Action |
|---|---|
| W / S or ↑ / ↓ | Pedal / reverse |
| A / D or ← / → | Steer |
| Space | Brake |
| E | Interact (pick up, deliver, chat, finish round) |
| B | Ring the bell (villagers wave back) |
| R | Back to the post office (if you get stuck) |
| Esc / P | Pause menu (save, load, restart day, volume) |
| M | Mute |
| F5 / F9 | Quick save / load |

Follow the compass at the top of the screen: it always points at your next
stop, with the distance. Floating parcels and light beacons mark the houses
that are waiting.

**The village:** post office, village shop, five cottages (Rose, Brook,
Hilltop, Orchard, Pond), Valley Farm with sheep, a river with Brook Bridge,
Mill Pond with a dock, a rideable hill with a summit bench, and Mabel's
garden gate — which opens for you after your first delivery and stays open.

**Villagers:** Mabel on the green, Old Tom by the farm, Priya outside the
shop. Chat with E; their lines change once the gate is open.

**Seasons (turn every three days, or test from the pause menu):**
- **Spring** — blossom-bright trees; the low riverside path floods and is
  blocked (the bridge stays dry).
- **Summer** — deep green, long evenings, lamps late.
- **Autumn** — orange trees, golden light.
- **Winter** — snow on roofs and ground, flowers gone, the pond freezes
  into a shortcut and the hill turns icy and slow.

Day/night runs through it all: windows glow, street lamps light, and your
bike has a headlamp. The round never fails — finish whenever, then start
the next day from the summary screen. Progress autosaves at each summary;
trust and the garden gate persist across days.

## Run it

Requires **Godot 4.7.2 stable, Standard build** (not .NET) with export
templates matching 4.7.2 exactly. Download from
https://godotengine.org/download — no installer, just unzip and run.

```sh
godot --path .            # play the game
godot --path . --editor   # open the project in the editor
```

Headless check of the whole game (title → pickup → deliveries → summary →
next day → dialogue/pause/respawn → seasons → save/load → riding feel →
bridge crossing):

```sh
godot --headless --path . -- --autotest
# prints AUTOTEST PASS and exits 0. That run is 50 checks.
```

Screenshots of the real game (needs a display or Xvfb):

```sh
xvfb-run godot --path . --resolution 1280x720 \
  res://tools/screenshot_harness.tscn -- --shots=/tmp/postmark-shots
```

## Tweak how the bike feels

No code required. Open the project in Godot, double-click
`scenes/player_bike.tscn`, click the **PlayerBike** node, and adjust the
riding numbers in the Inspector (top speed, pedalling, brakes, steering,
lean, camera). Top speed is in metres per second — **14 is about 50 km/h**.

## Export

Windows and Linux presets are committed in `export_presets.cfg` (single-file
builds, game data embedded). With the 4.7.2 export templates installed
(Editor → Manage Export Templates):

```sh
godot --headless --export-release "Windows Desktop" builds/windows/postmark-valley.exe
godot --headless --export-release "Linux" builds/linux/postmark-valley.x86_64
```

Godot games ship on Steam as a native Windows export uploaded via SteamPipe.
No Steam fee has been paid and no store page exists — do not pay the $100
Steam Direct fee until the game has had a proper human playtest.

## Project layout

```
project.godot
export_presets.cfg         # Windows + Linux, single-file builds
icon.svg
scenes/main.tscn           # root scene (the village is built in code)
scenes/player_bike.tscn    # the bike. Feel numbers live on this node.
scripts/
  main.gd                  # game flow, HUD/menus, objectives, save/load, autotest
  bike_controller.gd       # CharacterBody3D bike: pedal / steer / lean / bell
  village_builder.gd       # the whole village from simple shapes
  delivery_manager.gd      # daily rounds, rotating targets, trust
  season_manager.gd        # Season enum + RouteState table
  day_cycle.gd             # day/night, sun
  dialogue.gd              # villagers' chat lines
  audio_manager.gd         # synthesised music + sound effects, volume/mute
tools/
  screenshot_harness.gd    # renders PNG viewpoints of the real game
docs/
  steam-cozy-game-decision-aid.md   # concept, twist options, Steam notes
  postman-vertical-slice-plan.md    # the original vertical-slice plan
```
