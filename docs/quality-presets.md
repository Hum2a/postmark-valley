# Graphics quality presets (#59, restored in #330)

Pick **Graphics quality: Low / Medium / High** in the pause menu. The
choice applies immediately, without a restart, and is saved as
`graphics_quality` in `user://settings.json` next to the audio and
accessibility settings (a legacy nested `graphics.quality` value from
the original #60 build is still read). Values live in
`scripts/quality_presets.gd` and are applied by `apply_quality()` in
`scripts/main.gd`; `set_quality()` is the player-facing apply-and-save
path, while `apply_quality()` alone never writes settings.

| Setting | Low | Medium (default) | High |
|---|---|---|---|
| Directional shadow atlas | 1024 | 2048 | 4096 |
| MSAA (3D) | off | off | 4x |
| 3D render scale | 0.75 | 1.0 | 1.0 |
| Directional shadow distance | 70 m | 110 m | 110 m |
| Shadow blur | 0.8 | 1.35 | 1.8 |
| Seasonal particles | 35% | 100% | 100% |
| Grass tufts | hidden | shown | shown |
| Glow | off | on | on |

Medium is exactly the current shipped look under the Compatibility
renderer, so the default changes nothing. It deliberately differs from
the original #189 Medium (2x MSAA, 70% particles): later rendering
optimisations turned MSAA off and kept full particle counts, and
restoring the presets must not undo them. Low instead earns its
headroom from the 0.75 render scale, shorter shadow reach, fewer
particles, no grass and no glow. Grass stays hidden in winter on every
preset, and changing season never brings it back on Low. An
unrecognised saved value falls back to Medium.

## Measuring Low

The existing performance benchmark takes a preset flag and prints the
full configuration on its `BENCHMARK META` line, so a Low run is
identifiable from its output alone. It applies the preset at runtime
only — the player's saved choice is not rewritten.

```sh
godot --path . --audio-driver Dummy --rendering-method gl_compatibility \
  --resolution 1280x720 res://tools/performance_benchmark.tscn \
  -- --benchmark --quality=Low
```

`--quality=Medium` (the default) and `--quality=High` work the same
way. See [performance.md](performance.md) for how to read the results.

Low is aimed at integrated graphics and Steam Deck-class hardware, but
no frame rate is claimed for it: whether it holds any particular FPS
there needs a benchmark run on that physical hardware, recorded with
the exact build, resolution and preset. The headless autotest only
verifies that the settings apply, change and persist.
