# Steam Deck Verified checklist (#83)

Status against Valve's Deck Verified criteria, as of this stack.
"Flagged" = needs a real Deck or Humza/Steam-account step.

| Criterion | Status | Evidence |
|---|---|---|
| Controller input everywhere | ✅ Done | Riding bindings (#62), menu navigation D-pad/stick/A/B (#63), map/journal/photo on pad |
| Default resolution 1280x800 | ✅ Done | First-run Deck defaults seed 1280x800 fullscreen (`scripts/steam_deck.gd`); HUD screenshot at 1280x800 in `docs/ui-scaling/` |
| Readable text at default size | ✅ Done | Deck defaults seed Large text (1.15x); text-size options in #69 |
| No launcher / no compatibility tool fiddling | ✅ Done | Single Godot executable, Linux export preset exists; no third-party launcher |
| On-screen keyboard where text entry is needed | ✅ N/A | The game has no text entry fields |
| Icons/glyphs match Deck controls | ⚠️ Flagged | Menus say "Pad A/B/LB/RB" in words (#62 labels); drawn glyph icons would be nicer — needs art pass |
| 30+ FPS at default settings | ⚠️ Flagged | Cannot verify: this VM renders in software (~1 FPS at 720p in `tools/renderer_bench.tscn`). Low preset targets Deck-class GPUs (#59) and LOD ranges (#78) cut far-prop cost, but the number needs a real Deck or Deck-class GPU run |
| Suspend/resume | ⚠️ Flagged | Focus-loss auto-pause + save on close (#82) should cover it; verify on hardware |
| Steam Input default config | ⏳ In stack | #100 (later in this stack) ships the config + upload instructions; uploading needs Humza's Steamworks account |
| Overlay pause | ⏳ In stack | #101 (later in this stack), code-prep until GodotSteam lands (#93) |

## First-run defaults on Deck
1280x800 fullscreen, VSync on, 60 FPS cap, Low quality preset, Large
text. Only seeded when no settings exist yet — player choices always win.
