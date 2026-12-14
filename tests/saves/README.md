# Save compatibility fixtures

These are synthetic, fixed inputs for `./build.sh test`, not player saves.

- `v2.json` models the former flat `savegame.json` that migrates into slot 1.
- `v3.json` models the current slot envelope with metadata and game state.

Keep the fixtures frozen when moving to a new save format; add a new file for the new format. The test writes copies into isolated per-fixture directories, reads them through the game’s save loader, and checks that the result can be reopened. No v1 writer was verified, so these fixtures do not claim v1 compatibility.
