# Audio mix notes (#54)

Goal: cosy and clear — music under everything, dialogue/UI on top,
nothing clipping. All sounds are synthesised; levels below are the
defaults a fresh player hears (per-bus sliders in #61 can change them).

## Buses (defaults)

| Bus | Default | Carries |
|---|---|---|
| Master | 0.80 | everything; limiter ceiling −1 dB, threshold −6 dB |
| Music | 0.55 | season/title themes (−7 dB + low-pass at night, #48) |
| SFX | 0.90 | bell, pickup, gate, bike, tyres, sheep, chimneys |
| Ambience | 0.70 | birds, river, wind, rain, insects (layers −34…−13 dB) |
| UI | 0.80 | hover/select/back/open/page, delivery jingle |
| Voice | 0.90 | villager babble (−4 dB per syllable), hums |

## Layer notes

- Music pads peak ≈0.28, plucks ≈0.09 — deliberately under SFX.
- Tyres −26…−9 dB by speed; freewheel −24…−13 dB; chain −26…−16 dB.
- Positional sources: river −11 dB/42 m, sheep −13 dB/26 m,
  chimneys −17 dB/20 m, villager hum −16 dB/13 m (inverse-distance).
- Every synthesised stream peaks below 0.98 (autotest scans them all);
  the Master limiter is the safety net when layers stack.

## Re-checking

Run `./build.sh test` — the autotest fails if any stream peaks above
0.98 or the limiter goes missing. For a listening pass: title → ride
the main street at noon (music+birds+tyres), bridge at dusk
(river+insects), dialogue with each villager (Voice over Music).
