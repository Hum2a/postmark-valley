# Engine version policy — Godot 4.7.2 pinned

Postmark Valley is built with **Godot 4.7.2 stable, Standard build**
(not .NET), GDScript. The version is pinned everywhere it can drift:

| Where | Pin |
|---|---|
| `project.godot` | `config/features` includes "4.7"; header comment states 4.7.2 |
| `build.sh` / `build.ps1` | **Fail** (not warn) if `godot --version` isn't 4.7.2 |
| Export templates | Must be the 4.7.2 templates; build scripts check the folder |
| CI / deploy workflow | `GODOT_VERSION: 4.7.2` pinned in the Deploy workflow (Mudkip's lane — agents don't edit it; the build-script check above is the game-side guard) |
| README | States 4.7.2 up front |

Why pin: engine upgrades mid-project can change physics, rendering and
export behaviour silently. A cosy game with a working autotest gains
nothing from chasing point releases.

## When to upgrade
Only for a reason: a bug that blocks us, a platform requirement (e.g.
Steam Deck / store SDK), or after 1.0 ships. Never during a release
freeze, never "because it's out".

## Upgrade checklist (when the day comes)
1. Branch; bump every pin in the table above in one commit.
2. Open the project in the new editor; let it re-import; commit any
   `.import`/scene format changes separately from code changes.
3. `./build.sh test` — full autotest must pass; investigate every
   behaviour difference, don't just update expectations.
4. Export web + Windows + Linux; smoke-test each (title → Day 1 → save/load).
5. Human playtest ride (bike feel and camera are the canaries).
6. Mudkip updates the Deploy workflow pin to match; deploy only on
   Humza's say-so.
7. Update this doc and the README in the same PR.
