# Postmark Valley

A cosy low-poly 3D village postman game for Steam — delivery rounds on a bike,
with seasons changing the routes. Solo project, single-player, built in
**Godot 4.7.2** (Standard build, GDScript).

> The name *Postmark Valley* was a floated suggestion from the planning stage,
> not a final decision — it can be renamed later without touching the game.

## The game (vertical slice)

You're the new postman in a small valley village. Each day: pick up parcels at
the post office, ride your bike round the village, and deliver them to the
cottages. Earn residents' trust and shortcuts open up.

**The slice, playable now:**
- Grey-box village: post office (hub), village green + shop, 3 cottages, farm,
  riverside path, hill, frozen-pond area
- Bike movement — fast and breezy (W/S pedal, A/D steer, Space brake, B bell)
- Pick up 3 parcels at the post office (E) → deliver to 3 cottages (E)
- One NPC, Mabel, with 4 short chat lines (E near her on the green)
- Trust unlock: the first delivery opens the garden gate shortcut
- Day/night cycle (N advances 2 hours) and save/load (F5 / F9, `user://savegame.json`)
- **Seasons, proved in miniature (C cycles season):** a `Season` enum +
  `RouteState` table changes exactly 3 routes —
  - Spring rain floods the low riverside path (blocked)
  - Winter freezes the pond into a shortcut (open) and makes the hill icy/slow

**Explicitly out of the slice:** other residents, the full 7-day structure,
any story spine, strange parcels, Steam features, achievements, procedural
generation, combat.

## Run it

Requires **Godot 4.7.2 stable, Standard build** (not .NET) with export
templates matching 4.7.2 exactly. Download from
https://godotengine.org/download — no installer, just unzip and run.

```sh
godot --path .            # open the project in the editor
# or press F5 in the editor to play
```

Headless check of the whole loop (pickup → 3 deliveries → seasons → save/load):

```sh
godot --headless --path . -- --autotest
# prints AUTOTEST PASS and exits 0 when the slice loop verifies
```

## Export for Windows (Steam path)

A Windows Desktop export preset is committed in `export_presets.cfg`.
With the 4.7.2 export templates installed (Editor → Manage Export Templates):

```sh
godot --headless --export-release "Windows Desktop" builds/windows/postmark-valley.exe
```

Godot games ship on Steam as a native Windows export uploaded via
SteamPipe. No Steam fee has been paid and no store page exists — do not pay
the $100 Steam Direct fee until the vertical slice plays well.

## Project layout

```
project.godot
export_presets.cfg
scenes/main.tscn            # root scene (village/bike are built in code)
scripts/
  main.gd                   # wiring, HUD, input, save/load, autotest
  bike_controller.gd        # CharacterBody3D bike: pedal / steer / lean / bell
  season_manager.gd         # Season enum + RouteState table
  delivery_manager.gd       # satchel, pickups, deliveries, trust
  day_cycle.gd              # day/night, sun
  dialogue.gd               # Mabel's chat lines
  village_builder.gd        # grey-box village, route blockers, markers
docs/
  steam-cozy-game-decision-aid.md   # concept, twist options, Steam notes
  postman-vertical-slice-plan.md    # the full vertical-slice plan
```

## Plans

The full planning documents live in `docs/`:
- `docs/steam-cozy-game-decision-aid.md` — concept, twist shortlist, Steam facts
- `docs/postman-vertical-slice-plan.md` — vertical-slice spec, engine setup,
  first-session checklist
