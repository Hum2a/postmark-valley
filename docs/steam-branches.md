# Steam branches — default, beta, and playtest

This note is the plan for Steam **branches** on Postmark Valley, and the
setup steps for Humza. A branch is a named slot on Steam that points at
one uploaded build. Testers can opt into a newer slot. Everyone else
keeps the build that sits on **default**.

Nothing in this file is live yet. There is **no Steam App ID** in the
repo, and none is invented here. Issue
[#92](https://github.com/Hum2a/postmark-valley/issues/92) is still open
for Humza to create the app and post the real App ID. Depot IDs are the
same: the templates still use placeholders.

Related reading already in the repo:

- [`steam/README.md`](../steam/README.md) — SteamPipe templates, local
  `steamcmd` upload, and the GitHub secret **names**
- [`.github/workflows/steam-upload.yml`](../.github/workflows/steam-upload.yml)
  — manual CI upload, **beta only**
- [`steam/app_build.vdf`](../steam/app_build.vdf),
  [`steam/depot_windows.vdf`](../steam/depot_windows.vdf),
  [`steam/depot_linux.vdf`](../steam/depot_linux.vdf) — secret-free VDF
  templates
- [`docs/playtest-builds.md`](playtest-builds.md) — zip files for testers
  **before** the game is on Steam
- [`docs/release-checklist.md`](release-checklist.md) and
  [`docs/launch-day.md`](launch-day.md) — when a build is allowed to go
  live

Valve’s own pages, for the screens named below:

- [Branches (Betas)](https://partner.steamgames.com/doc/store/application/branches)
- [Builds](https://partner.steamgames.com/doc/store/application/builds)
- [Uploading to Steam](https://partner.steamgames.com/doc/sdk/uploading)
- [Testing on Steam](https://partner.steamgames.com/doc/store/testing)

## Words used here

| Word | Meaning |
|---|---|
| **App ID** | The number Steam gives the game. Placeholder in this repo: `YOUR_APP_ID`. Real value comes from Steamworks after #92. |
| **Depot** | One platform’s files. This game has a Windows depot and a Linux depot. Placeholders: `YOUR_WINDOWS_DEPOT_ID` and `YOUR_LINUX_DEPOT_ID`. |
| **Build** | One upload of those depots. Steam gives it a **Build ID**. Write that number down. |
| **Branch** | A named pointer to one Build ID. Steam also calls these **betas**. |
| **Set live** | Point a branch at a Build ID so Steam starts sending that build to people on that branch. |
| **SteamPipe** | Valve’s upload system (`steamcmd`). |

Steam branch names cannot contain spaces. Use the exact names **`default`**,
**`beta`**, and **`playtest`**. The CI workflow looks for the word `beta`.

## The three branches

| Branch | Who gets it | What it is for |
|---|---|---|
| **`default`** | Everyone who owns the game. Before release, that is mainly Steamworks partner accounts (and anyone who redeemed a key). After release, this is the public game. | The build Humza is willing to stand behind. CI **never** writes here. Valve also refuses to set `default` live from an upload script; that click is always in App Admin. |
| **`beta`** | People who opt in, and who know the password if one is set. | The landing place for every CI upload. A tagged build goes here first so it can be played from Steam before anyone on `default` sees it. |
| **`playtest`** | A smaller invited group, with a password. | An earlier or rougher build for friends and invited testers. It can sit on a different Build ID from `beta`. CI does **not** upload here today. |

How a tester switches: in the Steam library, right-click Postmark Valley →
**Properties** → **Game Versions & Betas**. Pick the branch. Steam then
downloads that branch in place of the one they had. To go back, they pick
**None** / default on the same tab.

### This `playtest` branch is not Steam Playtest

Steam also has a separate product called **Steam Playtest**: a second App
ID, with its own signup, used for closed testing. Whether to use that is
Humza’s decision on
[#106](https://github.com/Hum2a/postmark-valley/issues/106). This document
is only about a branch named `playtest` on the **main** app.

Before the game is on Steam at all, testers still get a zip. That path is
[`docs/playtest-builds.md`](playtest-builds.md), not this branch.

## Passwords and who should have access

Valve lets you put a password on a branch you create. People then need
that password before Steam will even show the branch name. Set the
password **before** the first build is set live on that branch. If a
build goes live first, anyone who can see the branch list may already
see the files.

Recommendations for this game:

| Branch | Password | Who to tell |
|---|---|---|
| **`default`** | None. This is the public slot. | Nobody needs a branch password. Access is “owns the game”. |
| **`beta`** | Yes, until Humza deliberately wants a public opt-in beta. | Humza, plus anyone helping test a tagged build. |
| **`playtest`** | Yes, always, while the build is unfinished. | Only the invited playtesters. Send the password in a private message, not in a public post, a commit, or a GitHub issue. |

Keep the passwords in a password manager Humza already uses. Do **not**
put them in this repo, in Actions secrets, or in chat logs that get
pasted into tickets.

A password is not a substitute for Steam ownership. A tester still needs
the game on their Steam account (partner access, a Dev Comp key, or a
release-override / beta key). Keys and Steam Playtest signup are covered
on Valve’s [Testing on Steam](https://partner.steamgames.com/doc/store/testing)
page, and they wait on Humza’s Steamworks account.

## What the repo does today

The templates and the workflow are already locked to **`beta`**:

- [`steam/app_build.vdf`](../steam/app_build.vdf) has `"SetLive" "beta"`
  and `"Preview" "1"` (a dry run: SteamPipe writes local files and does
  not upload).
- [`.github/workflows/steam-upload.yml`](../.github/workflows/steam-upload.yml)
  runs only when someone starts it by hand (**Actions → Steam Upload
  (beta only) → Run workflow**). It never runs on push or pull request.
- The workflow hard-codes `STEAM_BRANCH: beta`. It is not a workflow
  input. The inputs that **do** exist are:
  - `tag` — git tag to build, for example `v0.3.0` (required)
  - `description` — optional text shown in Steamworks
  - `dry_run` — preview only; default **true**
- After it fills in the templates, the workflow checks that `SetLive` is
  exactly `beta`, and it aborts if `SetLive` is `default` or `public`.
- Promoting a build to **`default`** is always Humza, in the Steamworks
  partner site.

CI therefore uploads to a **non-default** branch only. Today that branch
is **`beta`**. The **`playtest`** branch is part of this plan, but the
workflow has no `playtest` input. To put a build on `playtest`, upload
as usual (the Build ID appears on the Builds page), then set **that same
Build ID** live on `playtest` in App Admin. A later change could teach
CI to target `playtest`; that is not in the repo yet, and this document
does not pretend it is.

The VDF files still contain placeholders, not real IDs:

```text
YOUR_APP_ID
YOUR_WINDOWS_DEPOT_ID
YOUR_LINUX_DEPOT_ID
```

CI replaces those placeholders from GitHub Actions secrets. Local uploads
replace them in a **temporary copy** of the VDF files, never in a commit.
See [`steam/README.md`](../steam/README.md).

## Steamworks setup checklist (Humza)

Do these in order. Stop at any step that needs a decision or a fee.
Paying Steam Direct is [#90](https://github.com/Hum2a/postmark-valley/issues/90);
partner signup is [#91](https://github.com/Hum2a/postmark-valley/issues/91);
creating the app is [#92](https://github.com/Hum2a/postmark-valley/issues/92).

1. **Finish partner signup** if it is not done (#91). Tax, bank, and the
   Steam Direct fee are Humza’s calls. This checklist does not spend
   money.

2. **Create the Postmark Valley app** in Steamworks (#92). Copy the
   numeric **App ID**. Post it on #92. The App ID is not a password, but
   it still does not belong in the VDF templates until Humza chooses to
   put it there; CI can keep reading it from a secret.

3. **Create the two depots** if Steamworks has not already: one Windows
   depot and one Linux depot. Copy:
   - Windows depot ID → secret `STEAM_WINDOWS_DEPOT_ID`
   - Linux depot ID → secret `STEAM_LINUX_DEPOT_ID`
   - App ID → secret `STEAM_APP_ID`

   Do not invent these numbers. If a depot is missing, stop and create it
   in Steamworks.

4. **Check packages.** Partner accounts download through the **Dev Comp**
   package. Both depot IDs must be listed there, or Steam will not fetch
   the files. Valve explains this on
   [Testing on Steam](https://partner.steamgames.com/doc/store/testing).

5. **Make a dedicated build account.** Valve recommends a Steam account
   used only for uploads, with **Edit App Metadata** and **Publish App
   Changes To Steam**, and nothing else. Store its username and password
   as `STEAM_USERNAME` and `STEAM_PASSWORD`. If Steam Guard is on, the
   optional secret is `STEAM_CONFIG_VDF` (base64 `config.vdf`). Names
   and where to paste them are in [`steam/README.md`](../steam/README.md).
   Never commit those values.

6. **Open the Builds page** for the app (App Admin → Builds). Steam
   already has **Default**. That is the `default` branch.

7. **Create branch `beta`.** Use **Create new app branch**. Name: `beta`
   (no spaces). Add a short description testers will recognise, for
   example “Newer tagged build, not the public one”.

8. **Create branch `playtest`.** Same button. Name: `playtest`.
   Description, for example “Invited playtest build”.

9. **Set passwords before any build is live** on `beta` or `playtest`.
   On the Builds page, use the branch **Update** control and enter the
   password. Confirm both branches ask for a password.

10. **Add the GitHub Actions secrets** listed in
    [`steam/README.md`](../steam/README.md): `STEAM_USERNAME`,
    `STEAM_PASSWORD`, `STEAM_APP_ID`, `STEAM_WINDOWS_DEPOT_ID`,
    `STEAM_LINUX_DEPOT_ID`, and `STEAM_CONFIG_VDF` if Steam Guard is on.

11. **Dry-run the upload** once a real git tag exists. Start
    [Steam Upload (beta only)](../.github/workflows/steam-upload.yml)
    with that `tag` and **`dry_run` left true**. A dry run must not
    create a live Steam build. If the workflow fails because secrets or
    the tag are missing, fix that before a real upload.

12. **First real upload to `beta`.** Run the same workflow with
    `dry_run` **false**. When it finishes, open the Builds page and
    write down the new **Build ID**. Confirm `beta` points at that ID
    and `default` is unchanged.

13. **Play the `beta` build from Steam** on Windows and Linux if you
    can. Opt in with the branch password. Run the smoke test in
    [`docs/test-plan.md`](test-plan.md). Only after that should a build
    be considered for `default`.

## How CI uploads, and how a build reaches default

```text
git tag  →  Steam Upload (beta only)  →  Build ID lands on  beta
                                              ↓
                                    Humza plays it from Steam
                                              ↓
                         optional: set the same Build ID live on  playtest
                                              ↓
                         Humza sets that Build ID live on  default
```

Step by step after a successful real upload:

1. Open App Admin → **Builds** for the app.
2. Find the new build at the top of the list. Note the **Build ID**, the
   description, and the git tag from the workflow run.
3. Confirm **beta** is already on that Build ID (`SetLive` did that).
4. If invited testers should try this build (or an older one) separately
   from `beta`, set **that** Build ID live on **`playtest`**:
   - Choose the build
   - **Set build live for branch…** → `playtest`
   - **Preview Change**, then **Set Build Live Now**
5. When Humza is happy, promote **the same verified Build ID** to
   **`default`**:
   - Choose the build that was tested on `beta`
   - **Set build live for branch…** → `default`
   - **Preview Change**, then **Set Build Live Now**
6. If the game is already released, Steam asks for an extra confirmation
   (Steam Mobile Authenticator, or SMS). Approve it on Humza’s account.
7. On a tester PC that is **not** opted into `beta` or `playtest`,
   confirm Steam downloads the new default build.

Do not promote a Build ID that was never played from the `beta` branch.
Do not start the upload workflow with the idea of writing `default`; the
workflow will refuse.

Local `steamcmd` uploads follow the same rule: leave `"SetLive" "beta"`
in the temporary VDF, as [`steam/README.md`](../steam/README.md)
describes. Setting `default` live stays a portal click.

## Rollback — put the previous build back on default

If a promoted build is bad, point **`default`** at the last good Build
ID. You do not need to re-upload.

1. Open App Admin → **Builds**.
2. Find the previous Build ID that was live on `default`. This is why
   each promotion should be written down (Build ID, tag, date).
3. Select that older build.
4. **Set build live for branch…** → `default`.
5. **Preview Change**, then **Set Build Live Now**.
6. Approve the Steam Guard / SMS prompt if Steam asks.
7. On a PC that uses the default branch, confirm Steam updates back to
   the older build. Launch it and run the smoke test.

`beta` and `playtest` can stay on the newer (broken) Build ID while you
investigate, or they can be pointed back as well. Players on `default`
only see what `default` points at.

If the previous Build ID is unknown, the Builds page lists recent
uploads. Match the description and date. Do not guess a number.

## What this plan does not do

- It does not create a Steam app, pay a fee, or publish a store page.
- It does not upload a build. The workflow stays manual, and a real
  upload still needs Humza’s secrets and a start from the Actions tab.
- It does not change game code, scenes, or the upload workflow.
- It does not replace the zip playtest path used before Steam exists
  ([`docs/playtest-builds.md`](playtest-builds.md)).
