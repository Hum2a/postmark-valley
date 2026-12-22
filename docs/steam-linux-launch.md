# Steam Linux and Steam Deck launch options

This note is for the person filling in Steamworks. It says which file Steam
should start on Linux and Steam Deck, and which Steam Linux Runtime to pick.
It does not upload a build, publish a store page, or change the game.

In plain English:

- The **Linux depot** is the folder of Linux game files Steam downloads.
- A **launch option** is the Steamworks setting that tells Steam which file
  to run.
- The **Steam Linux Runtime** is Valve's container. Native Linux games run
  inside it so they see a known set of libraries, including on Steam Deck.

Related files: `steam/README.md` (how to upload), `steam/depot_linux.vdf`
(what goes in the Linux depot), `export_presets.cfg` (the Linux export),
`./build.sh linux` (builds that export).

## What the Linux build actually is

`./build.sh linux` writes one file:

```text
builds/linux/postmark-valley.x86_64
```

Checked on 22 December 2026 from this repo, Godot 4.7.2 stable, official
export templates:

| Check | Result |
|---|---|
| File type | ELF 64-bit LSB executable, x86-64, dynamically linked |
| Architecture in the export preset | `x86_64` |
| Permissions after export | `-rwxr-xr-x` (already executable) |
| Size | 84 MB (`embed_pck=true`, so the game data is inside the one file) |
| Other files in `builds/linux/` | none |
| Highest glibc symbol needed | `GLIBC_2.28` |
| Direct libraries (`ldd`) | `libc`, `libm`, `libdl`, `libpthread`, `librt`, and the 64-bit loader |

Godot loads graphics, window, and sound libraries when the game starts, not
when `ldd` first looks at the file. A graphical start on this Ubuntu machine
mapped OpenGL / Mesa, X11, ALSA, and PulseAudio. Steam's Linux runtime is
what supplies a predictable set of those libraries on other distributions
and on the Deck.

Keep the executable bit. A copy with the bit removed failed with
`Permission denied` (exit 126). SteamPipe keeps Unix permissions from the
files you upload. `.github/workflows/steam-upload.yml` already runs
`chmod +x` on this file before the upload. If you upload by hand, do the
same:

```sh
chmod +x builds/linux/postmark-valley.x86_64
```

The depot VDF maps every file in `builds/linux/` to the depot root, so after
install the path inside the game folder is simply:

```text
postmark-valley.x86_64
```

Do not add a leading slash, a `./`, or a `builds/linux/` prefix in
Steamworks. Valve's upload docs say the same: no leading slashes or dots.

## Exact Steamworks launch option

These settings live in the Steamworks partner site. They are not stored in
the VDF files.

1. Open the app in Steamworks.
2. Go to **Installation → General**.
3. Add a launch option with these values:

| Field | Value |
|---|---|
| Operating System | Linux + SteamOS |
| Executable | `postmark-valley.x86_64` |
| Arguments | leave empty |
| Working Directory | leave empty (the install folder) |
| Launch Type | Launch (default) |
| Description | Play Postmark Valley (optional) |
| Beta Branch | leave empty for the default branch; set `beta` only if this option is for the beta branch |

Leave Arguments empty for players. `--headless` and `--autotest` are for
developers and CI, not for the store launch option.

If a Windows launch option already exists, keep it. A typical pair is:

| OS | Executable |
|---|---|
| Windows | `postmark-valley.exe` |
| Linux + SteamOS | `postmark-valley.x86_64` |

Publish the Installation changes from the Steamworks Publish page after
saving. Until that publish happens, Steam clients still use the old
settings.

## Which Steam Linux Runtime to select

After the Linux launch option exists, go to **Installation → Linux Runtime**.
Valve's Steamworks docs say this menu only appears once a Linux launch
option is set. The runtime can be chosen per branch.

Pick **Steam Linux Runtime 4.0** (Steam app ID `4183110`).

Why this one, for this Godot 4.7.2 build:

- Valve's current Steam Runtime README recommends Steam Linux Runtime 4.0
  for new native Linux games.
- The official Godot 4.7.2 Linux template needs `GLIBC_2.28`. Runtime 4.0
  is based on Debian 13 and is newer than that.
- **Steam Linux Runtime 3.0 (sniper)** (app ID `1628350`, Debian 11,
  glibc 2.31) is the fallback if 4.0 is not offered in the partner menu
  yet. Sniper is new enough for `GLIBC_2.28`. Valve still lists sniper as
  the older of the two current native-game runtimes.
- **Do not pick Steam Linux Runtime 2.0 (soldier).** Soldier is the
  container Proton 5.13–7.0 uses, and it is also part of the older
  "Steam Linux Runtime 1.0 (scout)" tool. Valve's soldier notes say native
  Linux games cannot target soldier directly.
- **Do not leave the runtime unset** if you can avoid it. An unset native
  Linux game still defaults to the old scout runtime. Godot 4 needs a
  newer library stack than scout was built for.

On a player's Steam Deck, a native Linux game uses the runtime chosen
here. The player does not need to turn on Proton for the Linux depot.

Proton is the other path: Steam runs the **Windows** depot through Proton.
That is useful as a fallback, and it is not a substitute for setting the
Linux launch option and Linux Runtime. This repo ships both depots.

## Steamworks checklist

Do these in order. None of them happen automatically from git.

- [ ] Linux depot exists and is OS-restricted to Linux / SteamOS
      (`YOUR_LINUX_DEPOT_ID` in `steam/depot_linux.vdf`).
- [ ] A Linux build is uploaded (see `steam/README.md`). Uploads from this
      repo target the `beta` branch only.
- [ ] The uploaded Linux file is `postmark-valley.x86_64` at the depot
      root, and it is executable.
- [ ] **Installation → General** has the Linux launch option in the table
      above.
- [ ] **Installation → Linux Runtime** is **Steam Linux Runtime 4.0**
      (or sniper if 4.0 is not available).
- [ ] The Linux depot is in the packages that should own it (developer
      package while testing; store package when releasing). Valve's
      upload docs note that a missing package entry is why a Linux
      install can download zero files.
- [ ] Installation changes are published.
- [ ] On a real Steam Deck or desktop Linux Steam client: install the
      beta (or default) build, press Play, and confirm the native Linux
      binary starts. Then, separately, a Deck compatibility pass if Humza
      wants the Deck badge.

Supported Operating Systems on the store page is a later release step.
Leave that box until Humza is ready to show Linux on the store.

## What was run on this Linux machine

This cloud machine is Ubuntu 24.04.5 LTS, x86_64, glibc 2.39. It is not a
Steam Deck, and it has no Steam client, Steam Linux Runtime container,
Docker, or Podman.

What did run, on 22 December 2026:

1. `./build.sh test` with Godot 4.7.2 printed
   `AUTOTEST PASS — full game loop verified (255 checks, 145 fps in this run)`.
2. `./build.sh linux` wrote `builds/linux/postmark-valley.x86_64`.
3. `file`, `stat`, `readelf`, `ldd`, and `objdump -T` produced the table
   above. The official `linux_release.x86_64` template has the same
   `GLIBC_2.28` ceiling.
4. `xvfb-run` started the exported binary. The log began with
   `Godot Engine v4.7.2.stable.official.ed1daf0bf`. The process stayed up
   until it was stopped. This machine has no sound card, so Godot fell
   back to the dummy audio driver. OpenGL / Mesa was the graphics path
   in that run.
5. The same exported binary was run headless with the flags
   `.github/workflows/steam-upload.yml` uses:
   `./builds/linux/postmark-valley.x86_64 --headless --autotest`.
   The process started and printed 181 `AUTOTEST OK` lines, then these
   four `AUTOTEST FAIL` lines:

   - `F3 feel overlay exists in a debug build`
   - `F3 overlay toggles on`
   - `art direction sheet and season screenshots exist`
   - `reserved plots give room for 12-15 homes, layout image in docs`

   Those four checks look for a debug overlay and for `docs/` files that
   a release export does not pack. The editor autotest (`./build.sh test`)
   still passed. The Steam upload workflow currently treats a missing
   `AUTOTEST PASS` from the **release** binary as a reason to abort the
   upload. That is a separate CI / game-test issue; this launch-option
   note does not change game scripts.

## What still needs a real Steam Deck or Steam Linux Runtime

The checks above prove the Linux file is the right shape and that it
starts on this Ubuntu machine. They do **not** prove:

- Steam installing the Linux depot onto a Deck or a desktop Linux PC
- Steam launching `postmark-valley.x86_64` from the Play button
- The game running inside Steam Linux Runtime 4.0 or sniper
- Gamescope / Deck gaming mode, 1280×800, Deck controls, or suspend
- Proton running the Windows depot on Linux

Those steps need Humza's Steamworks app, a uploaded Linux depot, and a
real Steam client. After the launch option and runtime are published,
the honest test is: install on a Deck, press Play, and watch the native
Linux build start.
