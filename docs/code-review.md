# Code review sweep before beta (#142)

Fresh-eyes pass, 2026-12-14, after the MUD-178 split. Scope: main systems
(main, HUD, world presentation, bike, village builder, delivery, audio,
save), data files, build scripts. Autotest green throughout (209 checks).

## Healthy
- No TODO/FIXME/HACK markers in scripts. Deterministic seed in `_ready`.
- Data-driven residents/requests/stamps/cosmetics; adding content is
  adding files. Save system has slots, migration and crash-safe backups.
- State machine now guards transitions (MUD-197); strings externalised
  (#71); main.gd split into focused modules (MUD-178).

## Fixed in this PR
- Stale "55 checks" text in `build.sh` and `README.md` (now 200+).

## Findings filed as issues
- **#268** — 4 ObjectDB instances leaked at exit on every autotest run.
  Identified with `--verbose`: the music and wind `AudioStreamWAV` loops
  plus their two `AudioStreamPlaybackWAV`s — both players were still
  playing when the tree was freed. Fixed by stopping every player and
  clearing streams in `AudioManager._exit_tree`; autotest now exits with
  no leak warning (209 checks).
- **#269** — Hartleys/Wrens have dialogue/schedules (#15) but no NPC
  bodies in the village cast, so their chats are unreachable in game.
- **#270** — `data/story_beats.json` placeholder toasts disagree with the
  season schedule (Days 3/6); proposed text in `docs/story-script.md`,
  final fix waits on MUD-199.

## Watch-list (no issue; judgement calls for later)
- `village_builder.gd` is now the biggest file (1,461 lines) and
  `bike_controller.gd` 1,016. Both are cohesive (world building / bike),
  but village_builder is the next split candidate if it grows.
- `main.gd` still 1,191 lines of game flow — acceptable post-split;
  extracting flow itself is riskier than the benefit today.
- Placeholder resident names in 8 data files + Hartley/Wren first names
  await MUD-201; several docs/data notes flag this consistently.
- Accessibility settings hooks unwired — covered by #263–#266 (#139).
- Autotest runtime ~40–75s depending on machine load; fine for now,
  worth watching if checks keep growing past ~250.
