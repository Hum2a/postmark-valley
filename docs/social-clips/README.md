# Social clips (#123)

Short loops captured from the real game (HUD hidden), 36 frames each:

| Clip | Shows |
|---|---|
| village_orbit.gif/.mp4 | Slow orbit over the village, summer |
| season_change.gif/.mp4 | Same framing, four seasons turning |
| bell_wave.gif/.mp4 | Bell rings by Mabel on the green |

GIFs are 480px wide; MP4s 960x540. Regenerate / add more scenes:

```
xvfb-run godot --path . --resolution 1920x1080 res://tools/social_clips.tscn -- --out=/tmp/clips
python3 tools/make_social_clips.py /tmp/clips
```

⚠️ Honest scope: 3 loops at 540p here — this VM software-renders, so
1080p capture of 6-10 clips takes a very long time. On a real GPU the
same tool at `--resolution 1920x1080` produces the full set; add scenes
in `tools/social_clips.gd` (bike breeze ride-by, pond shortcut, night
lamps are good next ones).
