# Village Postman — vertical slice plan (Godot 4)
Prepared 2026-12-10 for Humza. This is the ready-to-start plan for when he's on desktop.
Nothing here has been built yet — the next step in chat was still unanswered: "Want me to
start the skeleton now?" (main chat, 2026-12-10 10:47). He then asked about a desktop app,
and was told there's a Mac app and muse.ai on desktop.

## Locked decisions (main chat, 2026-12-10, 09:59–10:48)
- Solo, single-player, 3D, cosy low-poly exploration, for Steam.
- **Village postman doing delivery rounds, on a bike — fast and breezy.**
- **Twist: seasons change the routes.** Rain floods the low path, snow opens the frozen
  pond shortcut, autumn leaves hide things. Same little village, different routes by season.
- **Engine: Godot 4** — Humza knows basically nothing about game dev and accepted the
  recommendation, on the condition he can upload it to Steam in the end. Confirmed: yes,
  Godot games ship on Steam (native Windows export + SteamPipe; GodotSteam only needed
  later for achievements/cloud saves).
- Scope guard from chat: keep seasons to **2–3 routes that actually change per season**,
  not four versions of everything.
- Earlier shape (still standing): 2–3 hour game, ~12–15 residents, a week of in-game days,
  trust unlocks shortcuts/requests/areas. Name ideas floated: *Postmark Valley*,
  *The Village Post*, *Letters to Larkspur* — none picked.

## Engine setup — do this first on desktop (verified 2026-12-10)
- **Use Godot 4.7.2 stable** (released 18 Aug 2026). Godot 4.8 is only at rc1 (27 Nov 2026)
  — not for a new project. Sources: https://godotengine.org/download/archive/ and
  https://godotawesome.com/godot-versions/
- Download from https://godotengine.org/download — **Standard build, not .NET** (GDScript is
  the Python-like one; .NET/C# adds nothing here). No installer: unzip and run the exe.
  Also available on Steam itself, but the website build is the one to use.
- In the editor: Editor → Manage Export Templates → download templates **matching 4.7.2
  exactly**, or exports will fail. Add a Windows Desktop export preset early, even before
  the game is good — it proves the Steam path works.
- Pin the version in the repo README and commit `export_presets.cfg`. Don't upgrade
  mid-project without a backup/commit.
- Steam, later only: $100 Steam Direct fee per game (recouped after $1,000 adjusted gross
  revenue), store page must be "Coming Soon" for at least 2 weeks, build review usually
  3–5 business days (one Nov 2026 report says it can now take up to 12 — allow a month
  for onboarding). **Don't pay the $100 until the vertical slice exists.**
  Sources: https://www.summerengine.com/make-great-games/publish-a-godot-game ,
  https://indietooling.com/posts/godot-4-7-steam-build-checklist ,
  https://godotsteam.com/tutorials/exporting_shipping/
- GodotSteam, later only: use the **GDExtension plugin** (keeps stock Godot templates) OR
  the pre-compiled GodotSteam editor (needs its own templates) — never mix the two.
  Not needed just to get the game on Steam.

## The vertical slice — the only thing to build first
Target: a playable 15-minute loop. If this feels good, the game exists; if not, fix this
before adding residents, seasons or story.

**Must contain:**
1. One small hand-built village: post office (hub), village green + shop, 3 cottages,
   farm, riverside path, hill, frozen-pond area. Reuse 3–4 low-poly cottage variants;
   signs/fences/gardens do the character work.
2. Bike movement — fast and breezy: pedal to accelerate, steering, a bell, gentle
   momentum (not a car sim). Suggested: `CharacterBody3D` with a simple custom bike
   controller (speed, turn rate, lean) rather than `VehicleBody3D`, which is heavier
   than this game needs. Camera follows behind, slightly high.
3. Pick up 3 parcels at the post office → ride to 3 marked cottages → deliver (walk up /
   press E at the door).
4. One NPC with 3–4 short chat lines, and one trust unlock (e.g. first delivery opens
   the garden shortcut).
5. Day/night change + save/load (day, parcels delivered, trust).
6. **Seasons, proved in miniature:** a season switch (at least Spring vs Winter) that
   changes exactly 2 routes, and nothing else yet:
   - Spring rain: low riverside path floods (blocked / slow) → detour via the hill path.
   - Winter: pond freezes → frozen-pond shortcut opens; hill path is icy/slow.
   Implement as a `Season` enum + a `RouteState` table (route → open/blocked/slow per
   season), not four separate maps. Autumn leaves hiding a collectible can be flavour
   added later, once the table works.

**Explicitly out of the slice:** the other 9–12 residents, the full 7-day structure,
the Undelivered Letters / any other story spine, strange parcels, Steam features,
achievements, cloud saves, procedural generation, combat.

## Suggested project layout (Godot 4, GDScript)
```
postmark-valley/            # repo name is a suggestion only — not created yet
  project.godot
  export_presets.cfg
  scenes/
    main.tscn               # village, post office, cottages, pond, hill
    player_bike.tscn        # CharacterBody3D + bike mesh + camera rig
    npc.tscn                # one resident, dialogue lines as data
    parcel.tscn / delivery_point.tscn
  scripts/
    bike_controller.gd      # accelerate / steer / brake / bell
    season_manager.gd       # Season enum, RouteState table, applies route states
    delivery_manager.gd     # satchel, pick up, deliver, trust
    day_cycle.gd            # day/night, save/load
    dialogue.gd             # short chat lines
  assets/                   # low-poly meshes, one warm palette
  README.md                 # Godot 4.7.2 pinned, how to run, how to export Windows
```

## First session checklist (desktop, ~1 hour)
1. Install Godot 4.7.2 Standard from godotengine.org/download; open it once.
2. Create the project (3D, GDScript), commit it to a new GitHub repo.
3. Grey-box the village: ground plane, post office box, 3 cottage boxes, pond disc,
   hill ramp — no art yet.
4. Bike controller: move, steer, stop, camera follow. Ride the grey-box village.
5. One parcel pickup → one delivery → "Delivered!" — the loop, before any polish.
6. Add the season switch + the 2 route changes above, then day/night + save/load.

## What to ask Humza (one question, when he's on desktop)
"Want me to start the skeleton now — Godot project, grey-box village, bike movement,
pick up and deliver 3 parcels, day/night — or do you want to install Godot first and
build it together step by step?" He knows nothing about game dev, so the second option
is the teaching path; the first is the faster path. Don't start the repo until he picks.

## Open / unverified
- No Godot project or repo exists yet (checked workspace 2026-12-10; only
  `steam-cozy-game-decision-aid.md` exists). Godot is not installed on this machine.
- No name picked; *Postmark Valley* is only a floated idea.
- The Undelivered Letters twist was recommended in chat but Humza picked seasons
  instead — don't re-pitch it as the spine; it could return later as flavour.
