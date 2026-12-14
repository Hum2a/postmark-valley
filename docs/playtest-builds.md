# Playtest builds — a zip for testers

Before the game is on a store, testers need a file they can double-click.
This is a free way to make that file. It does not put the game on a website,
and it does not spend money.

## One command

From the repo folder, on Linux or macOS:

```sh
./deploy/playtest.sh
```

On Windows (PowerShell):

```powershell
.\deploy\playtest.ps1
```

That builds the Windows game with Godot 4.7.2, then writes a zip here:

```text
builds/playtest/postmark-valley-playtest-<version>-<commit>.zip
```

`<version>` is `config/version` from `project.godot`. That line is not on
`main` yet (MUD-171 is marked done, but the line was not merged), so the
name says `unset` until it exists. `<commit>` is the git commit, so two
zips are easy to tell apart.

Send the zip yourself (email, a chat, a USB stick). The script does not
upload it.

## What is inside

- `postmark-valley.exe` — the game. The game data is inside the exe, so
  testers do not install Godot.
- `README.txt` — how to start, the controls, and ten feedback questions.
  It asks them to include the version line so you know which build they
  played. If you later send a form link, they can use that instead.

## A private GitHub download (optional)

GitHub can hold the zip as a **draft release**. A draft is a release page
that only people with access to the repo can see. It is not public until
someone presses **Publish**. This script can create the draft. It never
presses Publish.

```sh
./deploy/playtest.sh --draft
```

```powershell
.\deploy\playtest.ps1 -Draft
```

You need the GitHub CLI (`gh`) logged in (`gh auth status`). The draft is
tagged `playtest-<version>-<commit>`, which is separate from a real version
tag such as `v0.3.0`.

Do not publish that release unless you mean for the link to be public.
