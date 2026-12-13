# Trailer capture (#117)

## In-game camera paths
1. Press **F2** for photo mode (HUD hides — clean footage).
2. Fly to a framing, press **K** to record a keyframe. Repeat.
3. Press **P** to play the path back: the camera glides through your
   keyframes on a smooth spline (3s per leg). **C** clears the path.
4. Record with OBS/your capture tool, or use Movie Maker below.

## Capture at exactly 60 FPS (Godot Movie Maker)
Godot can render frame-perfect video regardless of machine speed:

```
godot --path . --write-movie trailer.avi --fixed-fps 60 \
  --resolution 1920x1080 res://scenes/main.tscn
```

Then drive photo mode / path playback as above; the .avi is written at
60 FPS. Convert with ffmpeg if needed:
`ffmpeg -i trailer.avi -c:v libx264 -pix_fmt yuv420p trailer.mp4`

Tips: hide HUD (photo mode does), warm-postcard filter (F) reads well
in trailers, and season/time can be set from the pause debug buttons in
debug builds before entering photo mode.
