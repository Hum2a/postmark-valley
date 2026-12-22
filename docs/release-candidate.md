# Release candidate build and freeze

This is the beginner-friendly checklist for issue **#148** (`R8`). A
**release candidate** (RC) is the build you would ship if nobody finds a
blocking bug. The planned tag is **`v1.0.0-rc`**.

This note prepares the steps, the freeze rules, and the manual GitHub
Actions workflow. It does **not** tag the repo, freeze `main`, deploy the
website, or publish a store build. Those actions wait until Humza says go,
and they also wait until bug bash week (**#136**) is finished.

Related notes:

- Broader release plan: [`docs/release-checklist.md`](release-checklist.md)
- Where a tagged build is archived: [`docs/release-archive.md`](release-archive.md)
- How to smoke-test a build: [`docs/test-plan.md`](test-plan.md)
- Engine pin (stay on Godot 4.7.2 during a freeze): [`docs/engine-version.md`](engine-version.md)

## Words used here

| Word | Meaning |
|---|---|
| Tag | A permanent name for one git commit, such as `v1.0.0-rc`. |
| Artifact | A built file you can download: the Windows `.exe`, the Linux binary, or the web folder. |
| Autotest | The game playing itself. A pass prints the line `AUTOTEST PASS`. |
| Feature freeze | From that moment, pull requests may fix bugs. New features wait. |
| Go / no-go | A short meeting or written decision: ship this commit as the RC, or stop and fix first. |
| Smoke check | A short play or boot test that catches a badly broken build. |

## What is already in the repo

| Piece | Where | What it does today |
|---|---|---|
| Pull-request checks | `.github/workflows/ci.yml` | On every PR and on `main`: autotest, plus Windows and Linux exports. No web export. No deploy. |
| Website deploy | `.github/workflows/deploy-cloudflare.yml` | Manual **Deploy** button. Builds the web game and publishes https://postmark.humza.website. Needs Cloudflare secrets. |
| Steam upload | `.github/workflows/steam-upload.yml` | Manual upload of a **tag** to the Steam **beta** branch only. Needs Steam secrets. Default `dry_run` is true. |
| Local / CI builds | `./build.sh` | `test`, `windows`, `linux`, `web`. Needs Godot 4.7.2. |
| RC build | `.github/workflows/release-candidate.yml` | Manual button. Autotest, then Windows + Linux + web artifacts. No secrets. No deploy. No tagging. |

`project.godot` on `main` still has no `config/version` line. Until that
line exists, web stamps and playtest zips say `unset`. The RC tag name
`v1.0.0-rc` is still the source name for this candidate. Do not invent a
`config/version` value in this runbook.

## Do not do these yet

Until Humza asks, and until **#136** is done:

- [ ] Do not create or push the git tag `v1.0.0-rc`
- [ ] Do not announce a feature freeze
- [ ] Do not start the **Deploy** workflow
- [ ] Do not start **Steam Upload**
- [ ] Do not publish a GitHub Release

The workflow in this repo can sit unused. Adding the button is not the
same as pressing it.

## Gate 0 — wait for bug bash (#136)

**#148** depends on **#136** (bug bash week). Before anyone tags an RC:

- [ ] **#136** is closed, or Humza has written that remaining bugs are
      accepted for the RC
- [ ] Every P1 / P2 bug from the bash is closed or triaged with a written
      reason
- [ ] `main` is the commit you intend to freeze
- [ ] The latest **CI** run on that commit is green, including `AUTOTEST PASS`

If **#136** is still open, stop here. You can still merge this runbook and
the workflow so they are ready.

## Gate 1 — go / no-go (Humza decides)

Hold this only after Gate 0. Write the answers on **#148** (and in Linear
or Projects if those copies exist).

**Go** only if every line is true:

- [ ] Bug bash week is done, or Humza waived it in writing
- [ ] `./build.sh test` on a fresh clone of the candidate commit prints
      `AUTOTEST PASS` (write down the check count)
- [ ] CI on that commit is green
- [ ] A human has smoke-tested title → Day 1 on at least one desktop build
      (see [`docs/test-plan.md`](test-plan.md) steps S1–S8)
- [ ] No open P1 bug (crash, cannot start, cannot save, cannot finish Day 1)
- [ ] Godot is still 4.7.2 Standard (`docs/engine-version.md`)
- [ ] Humza says **go**

**No-go** if any of these is true:

- [ ] **#136** is unfinished and Humza has not waived it
- [ ] Autotest failed, or CI is red
- [ ] A P1 bug is still open
- [ ] The candidate commit is not the one people reviewed
- [ ] Humza says **no-go** or has not answered

A no-go means: keep fixing, do not tag, do not freeze.

## Checklist A — tag `v1.0.0-rc` (only after a written go)

Do this on the candidate commit, from a clean checkout:

```sh
git fetch origin main
git checkout main
git pull origin main
git rev-parse HEAD
./build.sh test
```

Confirm the printed commit is the go commit, and that the log contains
`AUTOTEST PASS`.

Then, and only then:

```sh
git tag -a v1.0.0-rc -m "Postmark Valley 1.0.0 release candidate"
git push origin v1.0.0-rc
```

Check the tag:

```sh
git rev-parse v1.0.0-rc^{commit}
git ls-remote --tags origin v1.0.0-rc
```

The tag must point at the go commit. If it points somewhere else, stop and
ask Humza. Do not move a tag that other people have already fetched.

This tag is a release candidate. It is not `v1.0.0`. The later 1.0.0 tag
is a separate decision after RC testing.

## Checklist B — build all platforms

### Preferred: the manual GitHub Actions workflow

The workflow is **Release candidate**
(`.github/workflows/release-candidate.yml`). It runs only when a person
starts it. Pushing to `main` does not start it. Creating the tag does not
start it.

1. Open the repo on GitHub → **Actions** → **Release candidate** →
   **Run workflow**.
2. For the real RC, set:
   - **Use workflow from**: `main` (the workflow file must already be on
     `main`)
   - **ref**: `v1.0.0-rc`
   - **require_rc_tag**: true
3. Press **Run workflow**.
4. Wait for a green run. Open the run and download:
   - `postmark-valley-rc-windows`
   - `postmark-valley-rc-linux`
   - `postmark-valley-rc-web`
5. Keep the run URL on **#148**.

The workflow:

- checks out the ref you typed
- fails if `require_rc_tag` is true and that commit is not tagged
  `v1.0.0-rc`
- runs `./build.sh test` and fails unless the log contains `AUTOTEST PASS`
- builds Windows, Linux, and web with Godot 4.7.2
- runs the exported Linux binary headless with `--autotest`
- serves the web folder on localhost and checks `/`, `/index.wasm`,
  `/index.pck`, and `/version.json` return HTTP 200
- uploads the three artifacts for 30 days

It does not deploy, does not upload to Steam, does not create a GitHub
Release, and does not need repository secrets.

### Rehearsal before the tag exists

You can dry-run the same workflow on `main` (or another branch) **after**
this workflow file is on `main`:

- **ref**: `main`
- **require_rc_tag**: false

That rehearsal still does not tag, freeze, or deploy. It only proves the
button can build.

### Fallback: build on your own computer

Use this if Actions is unavailable. Install Godot 4.7.2 and the matching
export templates first (`./build.sh` prints the download links if they
are missing).

```sh
git fetch origin tag v1.0.0-rc
git checkout v1.0.0-rc
./build.sh test
./build.sh windows
./build.sh linux
./build.sh web
```

You should then have:

- `builds/windows/postmark-valley.exe`
- `builds/linux/postmark-valley.x86_64`
- `builds/web/index.html`, `index.wasm`, `index.pck`, and `version.json`

Optional local web check:

```sh
python3 -m http.server -d builds/web 8000
```

Open http://localhost:8000 and play title → Day 1.

Zipping Windows and Linux for a **draft** GitHub Release is described in
[`docs/release-archive.md`](release-archive.md). Creating that draft still
waits for Humza. Publishing it waits for Humza. This RC checklist does
not publish.

## Checklist C — smoke checks

A green workflow is necessary. A human still plays the candidate.

Record the tag, the commit, the workflow run URL, and who tested.

### Automated (from the workflow log)

- [ ] `./build.sh test` printed `AUTOTEST PASS`
- [ ] Windows export exists (`postmark-valley.exe`)
- [ ] Linux export exists (`postmark-valley.x86_64`)
- [ ] Linux binary itself printed `AUTOTEST PASS`
- [ ] Web files exist, including `version.json`
- [ ] Local web smoke check printed HTTP 200 for `/`, `/index.wasm`,
      `/index.pck`, and `/version.json`

### Human (about 10 minutes per platform you can run)

Use [`docs/test-plan.md`](test-plan.md) smoke test S1–S8, plus save/load:

- [ ] Windows: title → Day 1 → one delivery → pause → quit
- [ ] Linux: same path, if a Linux machine is available
- [ ] Web: same path in a desktop browser, from the downloaded web
      artifact served locally (this is not a live-site deploy)
- [ ] F5 save, quit, Continue restores the ride
- [ ] If a platform was not tested, write **not tested**, never **pass**

The live website is a separate **Deploy** run, and only when Humza asks.
Steam is a separate **Steam Upload** run, and only when Humza asks. The
Steam workflow checks out a tag, so it can use `v1.0.0-rc` later. Leave
`dry_run` true until Humza wants a real beta upload.

## Checklist D — feature freeze

Start the freeze in the same go decision as the tag, not before.

### Rules while frozen

- [ ] `main` accepts bug-fix pull requests only
- [ ] Each fix still needs a green autotest (`AUTOTEST PASS`)
- [ ] Each fix still goes through a pull request (no direct pushes)
- [ ] No new features, no new residents, no story changes, no engine
      upgrade (`docs/engine-version.md` already forbids upgrades during a
      freeze)
- [ ] No drive-by refactors
- [ ] Docs and CI-only fixes are allowed when they unblock a bug fix or
      the RC itself
- [ ] A fix that changes gameplay needs a short smoke check of the
      affected path
- [ ] If a fix lands on `main` after `v1.0.0-rc`, do **not** move the
      `v1.0.0-rc` tag. Tag a new candidate (`v1.0.0-rc.2`) only if Humza
      asks, and rebuild with the workflow

The freeze is a team rule. This repo change does not turn on GitHub
branch protection. Humza can add protection separately if he wants the
rule enforced by GitHub.

### What “fixes only” means

Allowed: crash fixes, broken saves, a quest that cannot be finished,
wrong collision, a menu that cannot be closed, a failed autotest.

Not allowed: a new mechanic, extra dialogue for flavour, a visual
overhaul, a new settings page, a Godot upgrade.

If you are unsure, ask on the issue before opening the pull request.

## Announcement templates

Post these only after Gate 1 is **go** and the tag exists. Humza edits
the wording. Do not post them as part of preparing this runbook.

### Linear (Mudkips Army)

Title: `Postmark Valley feature freeze — v1.0.0-rc`

```text
Postmark Valley is in a feature freeze for the 1.0.0 release candidate.

Tag: v1.0.0-rc
Commit: <full git sha>
RC build run: <GitHub Actions URL>
Bug bash: #136 <closed / waived by Humza on DATE>

Until 1.0.0 ships, please open pull requests for bug fixes only.
Each fix still needs AUTOTEST PASS and a normal PR review.

New features, story changes, and engine upgrades wait until after launch
or until Humza lifts the freeze.

How to build: docs/release-candidate.md
Issue: https://github.com/Hum2a/postmark-valley/issues/148
```

### Projects (projects.humza.website or the team board)

```text
FREEZE: Postmark Valley v1.0.0-rc

main is fixes-only. Tag v1.0.0-rc points at <short sha>.
RC artifacts: <Actions run URL>
No deploys or Steam uploads unless Humza asks.

Please do not start feature work on Postmark Valley until the freeze lifts.
Bug-fix tickets stay welcome.
```

### GitHub comment on #148

```text
Go for v1.0.0-rc.

Commit: <sha>
Tag: v1.0.0-rc
Release candidate workflow: <run URL>
Autotest: AUTOTEST PASS (<N> checks)
Smoke: Windows <pass/fail/not tested>, Linux <...>, web <...>

Feature freeze is now in effect: bug fixes only.
This comment does not deploy the website or publish to Steam.
```

## After the RC

- Testers play the RC artifacts.
- New bugs get GitHub issues (bug report template).
- Fixes land as PRs on frozen `main`.
- If the RC is still good, the later `v1.0.0` tag is a new decision.
- Launch day stays in [`docs/launch-day.md`](launch-day.md).
- Lifting the freeze is Humza’s call, written on **#148**.

## If something is wrong

1. Autotest or workflow red: do not tag. Fix the failure, then start again
   at Gate 1.
2. Tag points at the wrong commit: stop. Ask Humza. Do not force-push
   tags.
3. A P1 bug appears after the tag: freeze stays on, fix on `main`, and
   ask Humza whether to cut `v1.0.0-rc.2`.
4. Someone asks to deploy “because the RC exists”: Deploy is still a
   separate button, and only when Humza asks.
