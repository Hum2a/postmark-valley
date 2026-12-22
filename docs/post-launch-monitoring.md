# Post-launch review and bug monitoring

Setup guide for GitHub issue **#153** (roadmap R13). This is a **read-only**
plan: it summarises new Steam reviews and GitHub bug reports for Humza.
It **never replies** unless Humza approves the exact words.

Steam launch has **not** happened yet. Issue **#149** (submit the build for
Steam review) is still open. Until that is done:

- Do **not** turn on a daily or hourly scheduled routine.
- Do **not** invent a Steam App ID, publisher key, or other secret.
- Do **not** pretend reviews exist.

This note does not activate monitoring. It only puts the tools in the repo
so they are ready after launch.

## What you get

| Piece | What it does |
|---|---|
| `deploy/post-launch-digest.py` | Reads public Steam reviews (when an App ID exists) and GitHub issues labelled `bug`, then prints a Markdown digest. |
| `.github/workflows/post-launch-digest.yml` | Same digest, started by hand from the Actions tab. **Manual only.** No schedule. |
| `deploy/post-launch-digest.test.py` | Local tests that use invented fixture files, not real Steam reviews. |
| This file | How to run it, what is still a placeholder, and what stays Humza's call. |

The digest is for reading. Bug **fixes** still follow the triage rules in
`AGENTS.md`. Launch-day watching is also listed in `docs/launch-day.md`.

## Read-only rules

The helper and the workflow:

- Use HTTP **GET** only.
- Do not comment on GitHub issues.
- Do not reply to Steam reviews.
- Do not add labels, close issues, deploy, or publish.
- Do not spend money. No paid Steamworks key is required.

If a review or bug needs a public answer, draft the words for Humza. Post
nothing until he says yes.

## Placeholders and secrets

Nothing secret belongs in git.

| Name | Needed now? | What it is |
|---|---|---|
| `STEAM_APP_ID` | **No. Placeholder until the store page exists.** | Numeric Steam App ID. The Steam upload workflow already uses this secret name. The digest can also take it as a workflow input. Leave both blank until Humza has the real ID. |
| `YOUR_APP_ID` | Placeholder in `steam/*.vdf` | Same idea: not a real ID. The digest treats this token as "missing". |
| `GITHUB_TOKEN` | Provided automatically in Actions | Used only to **read** issues. The workflow asks for `issues: read`. |
| Steamworks Web API publisher key | **Not used** | Optional later if anonymous Steam rate limits become a problem. Do not create or paste one for this setup. |
| `STEAM_USERNAME` / `STEAM_PASSWORD` | **Not used** | Those belong to beta uploads (`steam-upload.yml`), not to reading public reviews. |

If `STEAM_APP_ID` is missing, the digest still runs. The Steam section says
reviews were not fetched. That is the correct result before launch.

## Run it on your computer

From the repo root, with Python 3:

```sh
python3 deploy/post-launch-digest.test.py
python3 deploy/post-launch-digest.py --skip-github
```

The second command skips Steam on purpose (no App ID) and does not call
GitHub. To include this repo's real `bug` issues:

```sh
python3 deploy/post-launch-digest.py
```

That lists whatever GitHub currently returns. An empty list is honest if
nobody has filed a bug yet.

After launch, when the real numeric App ID is known:

```sh
STEAM_APP_ID=123456 python3 deploy/post-launch-digest.py
```

Replace `123456` with the real ID from Steamworks. Do not copy a made-up
number into the repo.

The Steam request uses Valve's public reviews listing
(`IUserReviewsService/GetAppReviews`, with the older
`store.steampowered.com/appreviews/<appid>?json=1` URL as a fallback).
No login is required to read public reviews.

## Run it from GitHub Actions

The workflow is named **Post-launch digest**.

1. Open the repo on GitHub and click **Actions**.
2. Pick **Post-launch digest**.
3. Click **Run workflow**.
4. Leave **Steam App ID** blank until the real store page exists.
5. Wait for the green tick, then open the run summary. The Markdown digest
   is there, and a copy is kept as an artifact for 7 days.

The workflow does **not** run on push or pull request. It does **not** run
on a timer.

## After launch (Humza's call)

Issue #153's acceptance line is "Routine set up after launch." That step
waits on #149. When Humza wants a routine:

1. Confirm the store page is public and copy the real App ID into the
   `STEAM_APP_ID` secret (or type it into the workflow input).
2. Run the manual digest once and read it.
3. Only then decide whether a scheduled run is worth adding. A schedule is
   **not** in this setup.
4. Keep replies manual.

Until those steps happen, #153 stays open. This repo change **prepares**
the routine; it does not finish the post-launch activation.

## What this does not cover

- Automatic crash reports (#132) are a separate decision.
- Playtest form answers (`docs/playtest-form.md`) are not pulled in.
- Steam discussions and curator messages are not summarised yet.
- Game code, scenes, and scripts are unchanged.
