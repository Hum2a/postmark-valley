# Accessibility review (#139)

Reviewed 2026-12-14 against common game accessibility guidelines
(Game Accessibility Guidelines / Xbox Accessibility Guidelines themes:
motor, cognitive, vision, hearing, speech). Code-checked, not playtested —
Humza's ride (MUD-2) and playtest form Q8 (#88) are the human checks.
Depends on #69 (closed in the pile) — see the honest gap below.

## Already good
- **No timers, no fail states, no required speed.** The whole design is
  the accessibility feature: rounds wait, sorting is skippable and
  never timed, respawn returns to the road without punishment.
- **Controller + keyboard**, prompts switch glyphs by last input device.
- **Dialogue is text** (typewriter with full text available), large HUD
  type, high-contrast panels, objective + compass + distance always shown.
- **Volume slider, mute (M),** settings persist (`user://settings.json`).
- **Localisation-ready** (#71): strings externalised, pseudo-locale tested.
- Pause anywhere riding; autosave at day start/delivery/summary.

## Gaps found (issues filed)
1. **Settings hooks exist but aren't wired to UI.** `bike.reduce_motion`
   (MUD-154) has no toggle; HUD font sizes are fixed. #69 closed in the
   pile, but the player-facing settings didn't land — filed **#263**
   (reduce-motion + text-size settings, persisted).
2. **Markers lean on colour.** Delivery markers/compass need shape+label
   redundancy for colour-blind players — filed **#264**.
3. **Audio cues have no captions** (bell, chime, bonk) — filed **#265**.
4. **Controls aren't remappable** in-game — filed **#266**.

## Watch-list (no issue yet, check at playtest)
- Camera motion comfort (FOV widening, lean, hops) — reduce-motion (#263)
  should cover; verify with a motion-sensitive tester.
- Text contrast of toasts over bright snow/sky; prompt pulse animation.
- One-handed play: steering+pedal+brake is three inputs; consider
  auto-pedal toggle if playtesters ask.
- Reading load: dialogue ≤140 chars/line helps; keep it that way (#14).
- Photosensitivity: no flashing effects known; delivery FX are gentle
  pops — re-check if effects change.

## Verdict
Strong foundations by design; the remaining work is wiring settings that
mostly exist as hooks. #263–#266 are the follow-ups, labelled
`accessibility` + `agent:muse`.
