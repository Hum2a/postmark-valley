# Steam Input default configuration (#100)

The game already reads controllers directly (#62 bindings, #63 menu
navigation), so it works with no Steam Input config at all. These files
give players the nicer Steam Input experience (remapping through Steam,
Deck back buttons, community layouts):

- `game_actions.vdf` — the action manifest (action set `GameControls`).
- `default_controller_config.vdf` — the official default layout:
  RT pedal, LT brake, left stick steer, A interact, B back/reverse,
  X bell, Y post office, LB map, RB journal, Start pause, Back mute.
  This matches the in-game defaults in `scripts/input_bindings.gd` —
  keep the two in sync.

## ⚠️ Upload steps for Humza (Steamworks account)
1. Steamworks → App → Steam Input: upload `game_actions.vdf` as the
   action manifest (rename to `game_actions_<appid>.vdf` if Steamworks
   asks), and set the default configuration from
   `default_controller_config.vdf` (or recreate the mapping table above
   in the configurator and publish it as the official layout).
2. In the depot, the manifest ships next to the executable if using the
   Steam Input API path; with the current direct-gamepad reading it is
   only needed for Steam-side remapping.
3. Test on Deck + one Xbox/PlayStation pad: riding, menus, map/journal.

Until uploaded, controllers (including Deck) still work out of the box
through the in-game bindings.
