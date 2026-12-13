# Renderer comparison: Compatibility vs Forward+ (#76)

## What was run
Same viewpoint (spawn, spring morning, HUD on), 1280x720, via
`tools/renderer_bench.tscn`, launched once per renderer:

```
godot --path . --rendering-method gl_compatibility res://tools/renderer_bench.tscn -- --out=gl_compatibility.png
godot --path . --rendering-method forward_plus     res://tools/renderer_bench.tscn -- --out=forward_plus.png
```

## Result on this machine (honest version)
Both runs reported `method=gl_compatibility driver=opengl3`. This VM has
no GPU/Vulkan, so Godot silently fell back to Compatibility for the
Forward+ launch — the two screenshots below are therefore the *same*
renderer and prove only that the scene renders. Software-rendered FPS
(~0.8–0.9) is meaningless for the decision and is not quoted as evidence.

![Compatibility](gl_compatibility.png)
![Forward+ launch (fell back to Compatibility here)](forward_plus.png)

## What breaks / trade-offs (for Humza's decision)
- **Web build**: Forward+ does not support web exports. Switching would
  kill postmark.humza.website unless the web build stays on a separate
  Compatibility branch — two renderers to QA forever.
- **Steam Deck / low-end**: Compatibility (OpenGL) runs on older GPUs
  and Deck-class hardware with lower overhead; our low-poly scene does
  not need Forward+'s clustered lighting, SDFGI or volumetric fog.
- **Looks**: Forward+ would mainly buy nicer shadows/glow and many
  dynamic lights. The current look is already graded around
  Compatibility (ACES tonemap, glow, fog in `main.gd`).
- **Recommendation**: stay on Compatibility for Steam + web. Revisit
  only if a future feature needs Forward+-only rendering, and re-run
  this bench on a real GPU first — it prints method/driver/avg FPS.

No renderer switch is made in this PR; the decision is Humza's.
