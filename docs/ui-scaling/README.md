# UI scaling check (#72)

Captured with `tools/ui_scaling_shots.tscn` under Xvfb at each launch
resolution (images downscaled to 960px wide for the repo; capture size
in the filename). The project uses `canvas_items` stretch with `expand`
aspect, so the HUD canvas grows with the window: corner chips stay in
their corners, the objective stays top-centre, nothing is cut off.

| Resolution | Shape | Result |
|---|---|---|
| 1920x1080 | 16:9 | HUD fits, no overlap |
| 1280x800 | 16:10 (Steam Deck) | HUD fits; toast moved below the objective bar |
| 2560x1080 | ultrawide 21:9 | HUD fits, extra world at the sides |
| 3840x2160 | 4K | HUD fits (software-rendered capture, slow but correct) |

![16:9](hud-1920x1080.png)
![Steam Deck 16:10](hud-1280x800.png)
![Ultrawide](hud-2560x1080.png)
![4K](hud-3840x2160.png)

Re-capture any size with:
`xvfb-run godot --path . --resolution 1280x800 res://tools/ui_scaling_shots.tscn -- --out=/tmp/deck.png`
