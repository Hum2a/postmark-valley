# Graphics quality presets (#59)

| Setting | Low | Medium (default) | High |
|---|---|---|---|
| Directional shadow atlas | 1024 | 2048 | 4096 |
| MSAA | off | 2x | 4x |
| Seasonal particles | 35% | 70% | 100% |
| Grass tufts | hidden | shown | shown |
| Glow | off | on | on |
| Shadow blur | 0.8 | 1.35 | 1.8 |

Presets apply at runtime (`apply_quality()` in `scripts/main.gd`,
values in `scripts/quality_presets.gd`) and are chosen from the
graphics settings (#60). Low is aimed at integrated graphics and
Steam Deck; whether it holds 60 FPS there needs the P1 benchmark on
real hardware — the headless autotest only verifies the settings apply.
