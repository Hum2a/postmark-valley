# Bike stuck-spot sweep

From the root, with Godot 4.7.2 installed:

```sh
profile=$(mktemp -d)
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
godot --headless --import
godot --headless --fixed-fps 60 --disable-render-loop res://tools/stuck_sweep.tscn -- --stuck-sweep
```

This runs the game's bike controller on the actual collision geometry, without
starting a playthrough. The 8 m grid samples all four seasons from −56 m to
+56 m on each axis inside the hedges (225 points per season). At each point
the bike settles before attempting to pedal straight for 1.5 seconds, in up to
eight headings. A move of 2 m counts as an escape. It is a grid sample, not a
proof of reachability or an exhaustive test of corners or steering manoeuvres.

Each problematic point is printed as a `STUCK_SWEEP CSV` row, with the season,
coordinates and best distance. `invalid_spawn` means no heading settled at or
near the ground spawn (e.g. a grid point inside a building); it is reported
separately and does not fail the run. `stuck` means the bike settled but none
of the attempts escaped. The final `STUCK_SWEEP DONE` line prints total counts.
Exit 1 means at least one point needs investigation; exit 0 means no stuck
points were found. An interrupted run has no DONE line.
