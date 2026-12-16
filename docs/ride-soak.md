# Headless riding soak

From a clean checkout on Linux with Godot 4.7.2 and Python 3:

```sh
GODOT=/path/to/godot python3 scripts/tests/ride_soak.py /tmp/postmark-soak
```

The directory must not exist. The default is two real hours with a sample every
ten seconds. For a quick smoke test, use `--seconds 15 --interval 1`. Use a
dedicated checkout: Godot imports assets there. Data, configuration and cache
are isolated from player saves.

The driver starts the real main scene, skips the optional sorting panel, and
cycles through short riding legs in one loaded summer village. It presses the
normal pedal and steering actions, then resets the pose without rebuilding the
scene. Each completed leg must move at least two metres. The driver quits with
an error if it stops riding; a crash or shortened run is not a pass.

The output contains `godot.log`, `memory.csv` and `memory.svg`. The CSV and
chart measure Linux process resident memory (RSS), not GPU memory or live
allocations. Inspect the warm-up, late-run trend and peaks; stable RSS is evidence
only for this route and configuration. Keep the output alongside the commit,
Godot version, and machine details so later runs can be compared.
