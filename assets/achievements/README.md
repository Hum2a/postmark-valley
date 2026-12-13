# Achievement icons (#96)

64x64 PNGs, one unlocked + one locked (greyscale/dimmed) per achievement
in `scripts/achievements.gd`, named `<api_name_lowercase>.png` and
`<api_name_lowercase>_locked.png` — ready to upload in Steamworks when
the App ID exists (flagged in #93).

All original, drawn in code: regenerate with
`python3 tools/make_achievement_icons.py` (it fails loudly if an
achievement has no icon design).
