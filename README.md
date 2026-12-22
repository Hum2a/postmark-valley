# Postmark Valley

A cosy low-poly 3D village postman game — delivery rounds on a bike, with
seasons changing the routes. Solo project, single-player, built in
**Godot 4.7.2** (Standard build, GDScript). Everything in the village is
original procedural geometry and synthesised sound — no downloaded assets.

You're the new postman in a small valley village. Each day: pick up the
parcels at the post office, ride your round, deliver to the cottages, and
come back for the day summary. Tomorrow brings different houses — and every
few days the season turns, flooding paths, freezing the pond, and making
the hill treacherous.

## How to play

| Key | Action |
|---|---|
| W / S or ↑ / ↓ | Pedal / reverse |
| A / D or ← / → | Steer |
| Space | Brake |
| E | Interact (pick up, deliver, chat, finish round) |
| B | Ring the bell (villagers wave back) |
| R | Back to the post office (if you get stuck) |
| Esc / P | Pause menu (save, load, restart day, volume) |
| M | Mute |
| F5 / F9 | Quick save / load |

Follow the compass at the top of the screen: it always points at your next
stop, with the distance. Floating parcels and light beacons mark the houses
that are waiting. On Day 1 a tutorial hint in the bottom-left corner tells you
what to do next; the sorting mini-game starts on Day 3.

**The village:** post office, village shop, five cottages (Rose, Brook,
Hilltop, Orchard, Pond), Valley Farm with sheep, a river with Brook Bridge,
Mill Pond with a dock, a rideable hill with a summit bench, and Mabel's
garden gate — which opens for you after your first delivery and stays open.

**Villagers:** Mabel on the green, Old Tom by the farm, Priya outside the
shop. Chat with E; their lines change once the gate is open.

**Seasons (turn every three days, or test from the pause menu):**
- **Spring** — blossom-bright trees; the low riverside path floods and is
  blocked (the bridge stays dry).
- **Summer** — deep green, long evenings, lamps late.
- **Autumn** — orange trees, golden light.
- **Winter** — snow on roofs and ground, flowers gone, the pond freezes
  into a shortcut and the hill turns icy and slow.

Day/night runs through it all: the sky, fog and lamps ease through dawn,
dusk and night, windows glow, and your bike has a headlamp with a soft
light cone. The village is alive in small ways — chimney smoke, drifting
petals/leaves/snow by season, fireflies after dark, swaying trees,
bunting and laundry in the breeze, grazing sheep, circling birds, and
villagers who breathe, look at you, stroll, and wave back at the bell.
The bike leans and pitches with your riding, the front wheel and basket
move with the steering, and the camera follows with damped look-ahead. The round never fails — finish whenever, then start
the next day from the summary screen. Progress autosaves at each summary;
trust and the garden gate persist across days.

## Build it yourself

Everything needed is in this repo. You need two things installed first —
both free, neither has an installer:

1. **Git** — https://git-scm.com/downloads
2. **Godot 4.7.2 stable, Standard build** (not .NET) —
   https://godotengine.org/download/archive/4.7.2-stable/
   Download the zip for your system, unzip it, and the program inside
   *is* Godot. The build scripts below find it automatically if it's on
   your PATH as `godot`, in this repo folder, or in your Downloads folder;
   otherwise they tell you how to point at it.

To make the playable builds you also need Godot's **export templates**
(matching 4.7.2 exactly). One-time setup: open the project in Godot,
then **Editor menu → Manage Export Templates → Download and Install**.
(Playing and testing don't need the templates — only building does.)

### Windows (PowerShell)

```powershell
git clone https://github.com/Hum2a/postmark-valley.git
cd postmark-valley
.\build.ps1
```

That runs the 55-check autotest, then builds
`builds\windows\postmark-valley.exe` (double-click to play) and
`builds\linux\postmark-valley.x86_64`. If PowerShell refuses to run the
script, double-click `build.bat` instead — same thing.
`.\build.ps1 test` runs only the autotest; `.\build.ps1 windows` builds
only the Windows game.

### Linux / macOS (terminal)

```sh
git clone https://github.com/Hum2a/postmark-valley.git
cd postmark-valley
./build.sh
```

Same result: autotest, then `builds/windows/postmark-valley.exe` and
`builds/linux/postmark-valley.x86_64`. `./build.sh test` runs only the
autotest; `./build.sh linux` builds only the Linux game.

### Play or edit without building

With Godot on your PATH as `godot`, from the repo folder:

```sh
godot --path .            # play the game
godot --path . --editor   # open the project in the editor
godot --headless --path . -- --autotest   # 200+ checks, prints AUTOTEST PASS
```

Screenshots of the real game (needs a display or Xvfb):

```sh
xvfb-run godot --path . --resolution 1280x720 \
  res://tools/screenshot_harness.tscn -- --shots=/tmp/postmark-shots
```

### Building by hand (what the scripts do)

Windows and Linux presets are committed in `export_presets.cfg`
(single-file builds, game data embedded). What the Windows exe shows in
Explorer (icon, name, company, version) is explained in
`docs/export-metadata.md`. The output folders must exist
first — Godot won't create them:

```sh
mkdir -p builds/windows builds/linux
godot --headless --path . --export-release "Windows Desktop" builds/windows/postmark-valley.exe
godot --headless --path . --export-release "Linux" builds/linux/postmark-valley.x86_64
```

### A zip for playtesters

One command builds the Windows game and a zip with a README (controls and
how to send feedback). It does not upload the zip:

```sh
./deploy/playtest.sh          # Linux / macOS
.\deploy\playtest.ps1         # Windows
```

The zip lands in `builds/playtest/`. Details, including an optional private
GitHub draft (not a public release), are in `docs/playtest-builds.md`.

## Play in a browser (web build)

The same game compiles to a web version (WebAssembly) that runs in a
browser tab — no download. Build it with:

```sh
./build.sh web            # Linux / macOS
.\build.ps1 web           # Windows
```

That produces `builds/web/` (an `index.html` plus the engine files).
Serve the folder with any static file server and open it:

```sh
python3 -m http.server -d builds/web 8000
# then open http://localhost:8000
```

Notes for hosting it (e.g. Cloudflare Workers Static Assets / Pages):

- **Single-threaded build.** The Web preset has thread support off, so it
  needs **no special headers** — no COOP/COEP cross-origin isolation.
  Any plain static host works. The trade-off is some performance versus
  a threaded build; on a desktop browser it runs fine.
- **File sizes** (last measured Godot 4.7.2 release export; not remeasured
  in the size-check change):

  | File | Size | Uploaded? |
  |---|---|---|
  | `index.wasm` raw | 39,514,754 bytes (37.7 MiB) | No. Compression replaces it before upload. |
  | `index.wasm` gzipped | 10,084,297 bytes (9.6 MiB) | No. The site serves brotli, not gzip. |
  | `index.wasm.br` | 7,095,787 bytes (6.8 MiB) | Yes, as `/index.wasm`. |
  | `index.js` | 280 KB | Yes |
  | `index.pck` | 105 KB | Yes |
  | HTML, worklets, icons | under 50 KB combined | Yes |

  Total folder ≈ 39.9 MB raw, ≈ 10.3 MB gzipped, before the raw wasm is removed.
- **Cloudflare per-file limit:** Workers Static Assets and Pages cap a
  single file at 25 MiB. The Deploy workflow runs
  `node deploy/check-upload-size.mjs builds/web` after compression and
  **stops, with the file name and size, before anything is uploaded** if
  any file in that folder is 25 MiB or larger. The raw `index.wasm` is
  37.7 MiB, so it must not be in the upload. Workarounds, in order of preference:
  1. Serve the wasm pre-compressed: store `index.wasm` as the brotli or
     gzip size in the table above (both under the limit) and have the host
     send it
     with `Content-Encoding: br` (or `gzip`) and
     `Content-Type: application/wasm`. Browsers decompress transparently.
  2. Put `index.wasm` in Cloudflare R2 (no 25 MiB cap, free egress) and
     serve/redirect that one file from there; the rest stays in Static
     Assets.
  3. Host the whole folder somewhere without the cap (e.g. itch.io,
     GitHub Pages).
- **Saves** work in the browser: `user://` maps to IndexedDB, so
  progress persists per browser/origin. Clearing site data clears saves.
- **Controls are keyboard-only** for now — no touch controls yet, so
  phones can load it but not really play it. Desktop browser recommended.
- Audio starts after the first click/keypress (browser autoplay rules).

## Put it online (Cloudflare)

The web build is hosted at **https://postmark.humza.website**. Nothing goes
live by itself: pushing code to GitHub does **not** publish the game. You
publish it on purpose with one button.

**To publish the latest `main`:**

1. Open the repo on GitHub and click the **Actions** tab.
2. Pick **Deploy** in the list on the left.
3. Click **Run workflow**, leave the branch as `main`, and click the green
   **Run workflow** button.
4. Wait for the green tick (about 5 minutes), then open the site.

**Checks on every pull request.** The **CI** workflow
(`.github/workflows/ci.yml`) runs by itself when someone opens a pull
request, and again when that work lands on `main`. It downloads the same
Godot 4.7.2 editor the Deploy workflow uses, checks the official checksum,
and runs `./build.sh test`. The tick stays red unless the game prints
`AUTOTEST PASS`. CI does not publish the site and does not use any secrets.
Publishing is still the separate Deploy button below.

The same CI run also builds the downloadable game and attaches two files
GitHub keeps for **7 days** (the free-tier storage window):

- `postmark-valley-windows`
- `postmark-valley-linux`

To play a pull request without installing Godot:

1. Open the pull request on GitHub.
2. Open the **Checks** tab and select the **CI** run (or use the Actions tab
   and open that run).
3. On the run summary, scroll to **Artifacts** and download
   `postmark-valley-windows` or `postmark-valley-linux`.
4. Unzip it. On Windows, double-click `postmark-valley.exe`. On Linux, in a
   terminal: `chmod +x postmark-valley.x86_64` and then run
   `./postmark-valley.x86_64`.

The same artifacts are produced when CI runs on `main`. After 7 days GitHub
deletes them. They are not a release archive.

**What that workflow does** (`.github/workflows/deploy-cloudflare.yml`):

1. Downloads Godot 4.7.2 (Standard) and its export templates from the
   official Godot release on GitHub, and checks their SHA-512 checksums.
2. Runs the autotest (`./build.sh test`). If it fails, nothing is published.
3. Builds the web version (`./build.sh web` → `builds/web/`) and stamps
   it with a version (`builds/web/version.json` and a
   `postmark-valley-version` tag in the page). The version is the one in
   `project.godot` if that line exists, otherwise `unset`, plus the git
   commit, for example `unset+abc1234`.
4. Shrinks `index.wasm` (the game engine, about 38 MiB) into
   `index.wasm.br` (about 7 MiB) with brotli compression, using
   `deploy/compress-wasm.mjs`. Cloudflare won't store a single file bigger
   than 25 MiB, so the raw file is left out of the upload.
5. Measures every file in `builds/web`. If any file is 25 MiB or larger,
   the run stops and names that file. Nothing is uploaded.
6. Uploads `builds/web/` to the Cloudflare Worker **postmark-valley** with
   `wrangler deploy` (settings in `wrangler.toml`).
7. Checks that `/`, `/index.wasm` and `/index.pck` answer, then opens the
   live page in a headless browser (Chromium, via Playwright) and fails
   the run unless the Godot engine actually starts. "Headless" means the
   browser runs with no window.

**How the big file is served:** every file is served as a plain static file
except `/index.wasm`. For that one, a tiny Worker (`deploy/worker.js`)
sends the compressed `index.wasm.br` with `Content-Encoding: br` and
`Content-Type: application/wasm`. The browser unpacks it automatically, so
the game sees the normal file. No special COOP/COEP headers are needed
because the web build is single-threaded.

**One-time setup — repository secrets.** The workflow needs two secrets on
this repo: GitHub → this repo → **Settings** → **Secrets and variables** →
**Actions** → **New repository secret**:

- `CLOUDFLARE_API_TOKEN` — a Cloudflare API token that can deploy Workers
  and manage the `humza.website` zone.
- `CLOUDFLARE_ACCOUNT_ID` — the Cloudflare account ID.

Never paste these values into code, commits, issues or chat. If one is
missing, the workflow stops before deploying and says which.

There are no preview deployments: `workers.dev` and preview URLs are off,
and the only address is the custom domain.

### Deploying (for agents)

Full notes are in AGENTS.md.

- **When to deploy:** after your changes are merged to main and the autotest
  passes (./build.sh test).
- **Command:** ./deploy/deploy.sh (needs the GitHub CLI gh, logged in).
  It starts the Deploy workflow on main, waits for it, prints the run URL and
  result, and exits non-zero if it failed.
- **Success looks like:** "Result: success" and "Deploy succeeded", exit code 0.
  The workflow finishes with a smoke check of the live site, including a
  headless-browser boot check, so a green run means
  https://postmark.humza.website is serving a build that actually starts.
- **Game code never needs touching for deploys.** CI builds the web export
  from main itself.
- The Deploy workflow, deploy/, wrangler.toml and the repository secrets
  belong to Mudkip. Don't edit them; if a deploy fails for an infrastructure
  reason, flag it to Mudkip with the run URL.

## Tweak how the bike feels

No code required. Open the project in Godot, double-click
`scenes/player_bike.tscn`, click the **PlayerBike** node, and adjust the
riding numbers in the Inspector (top speed, pedalling, brakes, steering,
lean, camera). Top speed is in metres per second — **14 is about 50 km/h**.

Godot games ship on Steam as a native Windows export uploaded via SteamPipe.
No Steam fee has been paid and no store page exists — do not pay the $100
Steam Direct fee until the game has had a proper human playtest.

## Licences

Third-party notices are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md); credits text is in [docs/credits.md](docs/credits.md).

## Project layout

```
project.godot
build.sh / build.ps1       # one-command autotest + build (build.bat on Windows)
export_presets.cfg         # Windows + Linux single-file, Web (browser)
wrangler.toml              # Cloudflare hosting settings (web build)
deploy/                    # web hosting helpers: Worker, wasm compressor, deploy.sh
AGENTS.md                  # notes for agents, including how to deploy
.github/workflows/deploy-cloudflare.yml  # Deploy button (Actions tab)
.github/workflows/release-candidate.yml  # Manual RC build (Actions tab; no deploy)
icon.svg
scenes/main.tscn           # root scene (the village is built in code)
scenes/player_bike.tscn    # the bike. Feel numbers live on this node.
scripts/
  main.gd                  # game flow, HUD/menus, objectives, save/load, autotest
  bike_controller.gd       # CharacterBody3D bike: pedal / steer / lean / bell
  village_builder.gd       # the whole village from simple shapes
  delivery_manager.gd      # daily rounds, rotating targets, trust
  season_manager.gd        # Season enum + RouteState table
  day_cycle.gd             # day/night, sun
  dialogue.gd              # villagers' chat lines
  audio_manager.gd         # synthesised music + sound effects, volume/mute
tools/
  screenshot_harness.gd    # renders PNG viewpoints of the real game
  docs/
  test-plan.md                      # smoke test and full checklist for each build
  release-candidate.md              # RC tag, freeze rules, and go/no-go gate
  steam-cozy-game-decision-aid.md   # concept, twist options, Steam notes
  postman-vertical-slice-plan.md    # the original vertical-slice plan
  post-launch-monitoring.md         # read-only Steam review and bug digest (after launch)
```
