# Hotfix process — patch branch to Steam `beta`

This is the urgent-patch path for Postmark Valley. Use it when players
already have a broken build and waiting for the ordinary pull-request
cycle would leave that break live.

The target is **under one hour** from “this must ship” to a build sitting
on the Steam **`beta`** branch. Humza then promotes that build to
**`default`** in Steamworks. Agents and workflows never set `default`
live.

This page does not upload anything by itself. A real Steam upload still
needs Humza’s Steamworks app, the GitHub Actions secrets listed below,
and a git tag. On 22 December 2026 a local dry run checked the commands
that do **not** talk to Steam. The results are at the end of this file.

## Words used here

| Word | Meaning |
|---|---|
| **Hotfix** | A small, urgent fix for a live build. |
| **Patch branch** | A short-lived git branch that holds only that fix. |
| **Tag** | A name such as `v1.0.1` that points at one commit. The Steam upload workflow builds a tag, not a branch. |
| **`beta`** | The non-default Steam branch. Uploads from this repo go only here. |
| **`default`** | The Steam branch players get. Humza sets a build live here by hand. |
| **Autotest** | `./build.sh test`. It must print a line containing `AUTOTEST PASS`. |
| **Preview / dry run** | The Steam workflow input `dry_run`. The default is `true`, which sets SteamPipe `Preview=1` and does not upload. |

## When to use a hotfix, and when to use a normal pull request

Use a **normal pull request** when the game is not live yet, or when the
bug can wait: a typo, a missing sign, a polish issue, a crash that only
happens in the editor. Open the PR, wait for CI, and let Humza merge.

Use a **hotfix** only when a live build is harming players **now**:

- the game will not start
- a save is lost or cannot load
- the round cannot be finished
- a crash on launch or during the first delivery

If you are unsure, treat it as a normal pull request. A rushed upload is
harder to undo than a one-day wait.

A hotfix still goes through a pull request. Pushing the patch branch
does **not** run CI. `.github/workflows/ci.yml` runs on `pull_request`
and on `push` to `main` only.

## What this repo actually does

Checked against `main` at commit `179f7cc` on 22 December 2026:

- Godot is pinned to **4.7.2** Standard (not .NET). See `docs/engine-version.md`.
- `./build.sh test` runs the autotest only.
- `./build.sh windows` writes `builds/windows/postmark-valley.exe`.
- `./build.sh linux` writes `builds/linux/postmark-valley.x86_64`.
- `./build.sh windows` and `./build.sh linux` do **not** run the autotest.
  Run `./build.sh test` first, or run `./build.sh` with no argument to
  test and then build both desktop games.
- On Windows the same jobs are `.\build.ps1 test`, `.\build.ps1 windows`,
  and `.\build.ps1 linux`.
- The Steam workflow is **Steam Upload (beta only)**
  (`.github/workflows/steam-upload.yml`). GitHub lists it as active.
  It has **never been run** (0 runs as of this writing).
- That workflow starts only when someone dispatches it. It does not run
  on push, pull request, or a timer.
- It checks out `refs/tags/<tag>`. The `tag` input is required.
- It always uploads to Steam branch **`beta`**. That name is hardcoded
  as `STEAM_BRANCH: beta`. There is no input for `default`.
- `dry_run` defaults to **`true`**.
- The default git branch is `main`. GitHub returned an empty ruleset
  list. This token could not read classic branch-protection settings.
- There are **no git tags** on the remote yet. Until a release tag
  exists, the Steam workflow cannot check out a build.

Required GitHub Actions secrets (names only; never paste values into
chat, commits, or this file):

| Secret | Needed |
|---|---|
| `STEAM_USERNAME` | Yes |
| `STEAM_PASSWORD` | Yes |
| `STEAM_APP_ID` | Yes |
| `STEAM_WINDOWS_DEPOT_ID` | Yes |
| `STEAM_LINUX_DEPOT_ID` | Yes |
| `STEAM_CONFIG_VDF` | If Steam Guard is enabled on the build account |

This token could not list whether those secrets are already stored.
Humza adds them under **Repository Settings → Secrets and variables →
Actions**. `steam/README.md` describes the same names.

## Before you start the clock

1. Confirm the bug on the live build. Write down the Steam build and the
   git tag it came from.
2. Tell Humza you are starting a hotfix. He is the only person who
   promotes `beta` to `default`.
3. Have Godot 4.7.2 and the 4.7.2 export templates installed. The README
   section “Build it yourself” covers that.
4. Know the last live tag, for example `v1.0.0`. If no tag exists yet,
   stop: tag the live commit first (`docs/release-archive.md`), then
   come back.

Keep the change small. A hotfix is the broken thing and the test that
proves it, not a pile of nearby tidy-ups.

## Step-by-step patch branch flow

Times below are a guide for the under-one-hour target. Local autotest
and desktop exports on the dry-run machine took about one minute once
Godot was already installed. GitHub’s desktop CI job is allowed up to
45 minutes. The Steam upload job is allowed up to 60 minutes, so a slow
CI day can miss the hour. Start the local checks immediately.

### 1. Branch from the live tag (about 2 minutes)

From a clean checkout:

```sh
git fetch origin --tags
git checkout -b hotfix/short-bug-name v1.0.0
```

Replace `v1.0.0` with the tag that is actually live, and
`short-bug-name` with a few words for the bug.

If `main` has moved on and those extra commits must **not** ship, stay
on the live tag. Do not branch from `main` unless `main` **is** the live
build.

### 2. Make the fix

Change only what the bug needs. Game code, scenes, and scripts belong
to the game lane. Infrastructure files (`.github/workflows/`, `deploy/`,
`wrangler.toml`) stay untouched unless the bug is in those files.

### 3. Run the autotest (about 1 minute)

Linux or macOS:

```sh
./build.sh test
```

Windows:

```powershell
.\build.ps1 test
```

Pass means a line containing `AUTOTEST PASS`, and no `AUTOTEST FAIL`
lines. Do not rely only on the script’s closing “Autotest passed.”
message. If this fails, stop. Do not export, tag, or upload.

### 4. Build the desktop games

```sh
./build.sh windows
./build.sh linux
```

```powershell
.\build.ps1 windows
.\build.ps1 linux
```

Check the files exist:

```sh
test -f builds/windows/postmark-valley.exe
test -f builds/linux/postmark-valley.x86_64
```

Then run the same Linux binary check the Steam workflow runs:

```sh
chmod +x builds/linux/postmark-valley.x86_64
timeout 300 ./builds/linux/postmark-valley.x86_64 --headless --autotest
```

That command must also print `AUTOTEST PASS`. The Steam workflow aborts
if it does not.

**Current blocker (dry run, 22 December 2026):** on `main` at `179f7cc`,
`./build.sh test` printed `AUTOTEST PASS — full game loop verified (255
checks, 145 fps in this run)`. The exported Linux binary then printed
four `AUTOTEST FAIL` lines and exited 1, with no `AUTOTEST PASS` line:

- `F3 feel overlay exists in a debug build`
- `F3 overlay toggles on`
- `art direction sheet and season screenshots exist`
- `reserved plots give room for 12-15 homes, layout image in docs`

Until that exported-binary check passes, **Steam Upload (beta only)**
will stop at “Verify Linux build” even after a green editor autotest.
That is a game-side fix, tracked in #317. This hotfix page does not
change game code.

Play the bug once on the build you just made if you can. The smoke test
in `docs/test-plan.md` is the longer check; use as much of it as the
hour allows, starting with launch and the broken path.

### 5. Open a pull request so CI runs

```sh
git push -u origin hotfix/short-bug-name
```

Open a pull request into `main`. Wait for the **CI** checks:

- Worker routing
- Autotest (`./build.sh test` must print `AUTOTEST PASS`)
- Windows and Linux builds

The GDScript lint job is a warning only. It does not turn the pull
request red.

Do not merge unless Humza asks. For a true emergency he may merge
quickly; the tag in the next step must still point at the commit you
intend to ship.

If the live tag is behind `main`, also merge or cherry-pick the same
fix onto `main` in that pull request so the next ordinary build does
not lose it.

### 6. Tag the commit that will ship

The Steam workflow checks out `refs/tags/<tag>`. A branch name is not
enough.

Pick the next patch number after the live tag. If `v1.0.0` is live, the
hotfix is `v1.0.1`. Annotated tags match `docs/release-archive.md`:

```sh
git checkout <commit-you-are-shipping>
git tag -a v1.0.1 -m "Hotfix v1.0.1: short bug name"
git push origin v1.0.1
```

Do not reuse a tag. Do not move a tag that already shipped. Do not use
a `playtest-…` tag.

Pushing a tag does **not** start the Steam workflow.

### 7. Preview on Steam, then upload to `beta` only

Leave `dry_run` at its default (`true`) for the first dispatch. Preview
still needs the Steam secrets, still logs in with `steamcmd`, and still
builds from the tag. It sets SteamPipe `"Preview" "1"` and does not
upload.

From the repo, with `gh` logged in:

```sh
gh workflow run steam-upload.yml --ref main \
  -f tag=v1.0.1 \
  -f description="Hotfix v1.0.1: short bug name" \
  -f dry_run=true
```

Or on GitHub: **Actions → Steam Upload (beta only) → Run workflow**.
Use workflow ref `main` so the safety checks on `main` are the ones
that run. Put the hotfix tag in the **tag** input.

Watch the run:

```sh
gh run list --repo Hum2a/postmark-valley --workflow steam-upload.yml --limit 5
```

A good preview run:

- finds the tag
- prints `AUTOTEST PASS` from `./build.sh test`
- builds Windows and Linux
- prints `AUTOTEST PASS` from the exported Linux binary
- renders `"SetLive" "beta"` and `"Preview" "1"`
- finishes without setting `default` live

If preview fails, stop. Do not dispatch again with `dry_run=false`.

When preview is green, upload to **`beta`**:

```sh
gh workflow run steam-upload.yml --ref main \
  -f tag=v1.0.1 \
  -f description="Hotfix v1.0.1: short bug name" \
  -f dry_run=false
```

Never add a workflow input, VDF edit, or `steamcmd` command that sets
`default` or `public` live. The workflow refuses those names. Local
uploads in `steam/README.md` are also locked to `"SetLive" "beta"`.

This page’s dry run did **not** dispatch the workflow, push a tag, or
log in to Steam.

### 8. Check the `beta` build

In Steamworks, open the app’s SteamPipe builds list and confirm:

- a new build appeared
- it is live on **`beta`**, not on **`default`**
- the description matches the hotfix

Install the `beta` branch on a Steam account that can see it. Launch
the game, confirm the bug is gone, load a save from the previous build,
and finish one short round.

If `beta` is worse than the live build, do not promote it. See Rollback.

### 9. Humza promotes `beta` to `default`

Only Humza does this, in the Steamworks partner site:

1. Open the Postmark Valley app.
2. Open SteamPipe → Builds.
3. Select the hotfix build that is already on `beta`.
4. Set that build live on **`default`**.
5. Confirm the default branch now names the hotfix build.

Players keep the old `default` build until this step. Uploading to
`beta` does not change what most people launch.

After promotion, Humza (or whoever he asks) can publish a short note
and add the fix to the changelog. The web build at
https://postmark.humza.website is a separate Deploy workflow. A Steam
hotfix does not deploy the website. Deploy only when Humza asks
(`./deploy/deploy.sh`).

## Verification checklist

Copy this into the hotfix pull request or a note to Humza.

- [ ] Live tag and bug written down
- [ ] Patch branch created from that live tag
- [ ] `./build.sh test` printed `AUTOTEST PASS`
- [ ] `builds/windows/postmark-valley.exe` exists
- [ ] `builds/linux/postmark-valley.x86_64` exists
- [ ] Exported Linux binary `--headless --autotest` printed `AUTOTEST PASS`
- [ ] Pull request opened; CI Autotest and desktop jobs green
- [ ] New unused tag pushed, pointing at the commit to ship
- [ ] Steam workflow preview (`dry_run=true`) succeeded
- [ ] Steam workflow upload (`dry_run=false`) put the build on `beta` only
- [ ] `beta` install launches, bug is gone, previous save still loads
- [ ] Humza set that build live on `default`
- [ ] `main` contains the same fix

## Rollback

If `beta` is bad, leave `default` alone. Players on the public branch
never received the hotfix.

If Humza already promoted a bad build to `default`:

1. In Steamworks → SteamPipe → Builds, set the **previous known-good
   build** live on `default` again. That is the fastest undo.
2. Leave the bad build on `beta` until a corrected hotfix replaces it,
   or set `beta` back to the same known-good build.
3. Revert or fix the git commit on a new patch branch. Do not move the
   old tag. Ship the correction as a new tag (`v1.0.2` after `v1.0.1`).
4. Tell players if the bad build was live, including whether saves from
   that build still load (`docs/save-recovery.md`).

Do not force-push `main`. Do not delete the known-good tag.

## Dry run record — 22 December 2026

This was a local practice on `Hum2a/postmark-valley` `main` at
`179f7cc105fb52443a730f1c4adae28726181cec`. Godot reported
`4.7.2.stable.official.ed1daf0bf`. Nothing was uploaded to Steam. No
tag was pushed. The practice branch `hotfix/dry-run-151` was created
locally and not pushed. The Steam workflow was not dispatched.

| Check | Result |
|---|---|
| Remote tags (`git ls-remote --tags origin`) | Empty |
| GitHub tags API | Empty list |
| Practice branch from `main` | `hotfix/dry-run-151` at `179f7cc`; `git diff --stat main` empty |
| `./build.sh nosuch` | Exit 1. Printed `Unknown option 'nosuch'. Use: ./build.sh [all\|test\|windows\|linux\|web]` |
| `./build.sh test` | Exit 0. `AUTOTEST PASS — full game loop verified (255 checks, 145 fps in this run)` then `Autotest passed.` |
| `./build.sh windows` | Exit 0. `Built builds/windows/postmark-valley.exe (118M)`. This flag did not re-run the autotest. |
| `./build.sh linux` | Exit 0. `Built builds/linux/postmark-valley.x86_64 (84M)`. This flag did not re-run the autotest. |
| Linux binary `--headless --autotest` | Exit 1. Four `AUTOTEST FAIL` lines listed above. No `AUTOTEST PASS` line. |
| Local VDF render with dummy numeric IDs `480` / `481` / `482` | `"SetLive" "beta"` and `"Preview" "1"`. Guards for `default`/`public` did not match. Committed `steam/*.vdf` files were not edited. |
| Local tag `v0.0.0-dry-run` | Created, pointed at `179f7cc`, then deleted. Remote tags stayed empty. |
| `gh workflow view steam-upload.yml` | `Steam Upload (beta only)`, **Total runs 0** |
| Workflow safety strings | `workflow_dispatch` only; `STEAM_BRANCH: beta`; `dry_run` default `true`; checkout `refs/tags/${{ inputs.tag }}` |
| GitHub rulesets | `[]` |
| Classic branch protection API | HTTP 403 with this token; not verified |
| Actions secrets list API | HTTP 403 with this token; names above come from the workflow file |
| Steam login / upload | Not attempted |

The non-Steam commands in this page match the repo. A full rehearsal
that ends with a `beta` upload still needs: a real git tag, Steam
secrets, a passing exported Linux autotest, and Humza’s go-ahead.
