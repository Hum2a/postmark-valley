# SteamPipe Depot Scripts

This folder holds secret-free Valve **SteamPipe** VDF templates for uploading
Postmark Valley Windows and Linux builds to Steam.

In plain English:
- **SteamPipe** is Valve's command-line upload system (`steamcmd`).
- A **depot** is a bundle of game files for one platform (here: Windows and Linux).
- **VDF** files describe the app, which depots to include, and which files belong in each depot.

## Files

| File | Purpose |
|---|---|
| `app_build.vdf` | App-level build script linking the Windows and Linux depots. Sets `"SetLive" "beta"` and defaults `"Preview" "1"` (dry run). |
| `depot_windows.vdf` | Packages `builds/windows/` (expects `postmark-valley.exe`). |
| `depot_linux.vdf` | Packages `builds/linux/` (expects `postmark-valley.x86_64`). |

Linux and Steam Deck launch options (executable name, Steam Linux Runtime,
Steamworks checklist) are in `docs/steam-linux-launch.md`.

## Placeholders to replace

Once the Steamworks app and depots exist, replace these placeholders (in a
local copy, or via GitHub Actions secrets in CI):

- `YOUR_APP_ID` — numeric Steam App ID
- `YOUR_WINDOWS_DEPOT_ID` — numeric Windows x86_64 depot ID
- `YOUR_LINUX_DEPOT_ID` — numeric Linux x86_64 depot ID

Never commit passwords, Steam Guard codes, `config.vdf`, or tokens to this
repository.

## Branch safety

Both these templates and `.github/workflows/steam-upload.yml` only ever target
the non-default **`beta`** branch. They **never** set the `default`/`public`
branch live. Promoting a build to the default branch is always done by Humza
in the Steamworks partner portal.

## Local upload with `steamcmd`

1. **Test and export** from a clean checkout with Godot 4.7.2:

   ```sh
   ./build.sh test
   ./build.sh windows
   ./build.sh linux
   ```

   `./build.sh test` must print `AUTOTEST PASS`.

2. **Install `steamcmd`** from Valve's official documentation:
   <https://developer.valvesoftware.com/wiki/SteamCMD>

3. **Copy the templates into a temporary folder** outside git (so you don't
   accidentally commit real IDs) and fill in the placeholders:

   ```sh
   mkdir -p /tmp/postmark-steam
   cp steam/*.vdf /tmp/postmark-steam/
   # Edit /tmp/postmark-steam/*.vdf to replace YOUR_APP_ID, YOUR_WINDOWS_DEPOT_ID,
   # YOUR_LINUX_DEPOT_ID, and adjust ContentRoot / BuildOutput paths to point at
   # your repo's builds/ directory (absolute paths work best).
   ```

4. **Dry run first** (with `"Preview" "1"` left enabled in `app_build.vdf`):

   ```sh
   steamcmd +login <YOUR_BUILD_ACCOUNT_USERNAME> +run_app_build /tmp/postmark-steam/app_build.vdf +quit
   ```

   `steamcmd` will prompt for your password and Steam Guard code interactively.
   With `"Preview" "1"`, SteamPipe builds manifests locally in `BuildOutput`
   without uploading.

5. **Upload to `beta`**: change `"Preview" "1"` to `"Preview" "0"` in your
   temporary copy (leave `"SetLive" "beta"` as-is) and run the same command
   again. Verify the build appears on the `beta` branch in Steamworks.

## Automated uploads (CI)

`.github/workflows/steam-upload.yml` is a **manual dispatch-only** workflow
that builds a specified git tag, runs the autotest (including headless Linux
binary verification), and uploads to the **`beta`** branch only.

### GitHub Actions secrets required (names only)

Humza should add these under **Repository Settings → Secrets and variables → Actions**:

| Secret name | Required | Description |
|---|---|---|
| `STEAM_USERNAME` | Yes | Dedicated Steam build account username (restricted to uploading builds only) |
| `STEAM_PASSWORD` | Yes | Password for the dedicated Steam build account |
| `STEAM_CONFIG_VDF` | If Steam Guard is enabled | Base64-encoded `config.vdf` from a cached `steamcmd` login for the build account |
| `STEAM_APP_ID` | Yes | Numeric Steam App ID |
| `STEAM_WINDOWS_DEPOT_ID` | Yes | Numeric Windows depot ID |
| `STEAM_LINUX_DEPOT_ID` | Yes | Numeric Linux depot ID |
