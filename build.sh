#!/usr/bin/env bash
# Postmark Valley — one-command test + build (Linux / macOS).
#
# Usage:
#   ./build.sh            run the autotest, then build Windows + Linux
#   ./build.sh test       run the autotest only
#   ./build.sh windows    build only builds/windows/postmark-valley.exe
#   ./build.sh linux      build only builds/linux/postmark-valley.x86_64
#   ./build.sh web        build only builds/web/ (playable in a browser)
#
# Needs Godot 4.7.2 stable, Standard build (not .NET), with the matching
# 4.7.2 export templates installed. If Godot isn't on your PATH, point
# the GODOT variable at it, e.g.:
#   GODOT=~/Downloads/Godot_v4.7.2-stable_linux.x86_64 ./build.sh
set -u
cd "$(dirname "$0")"
ROOT="$(pwd)"
WANT="${1:-all}"

say() { printf '%s\n' "$*"; }
die() { printf '\n%s\n' "$*" >&2; exit 1; }

# --- Find Godot -------------------------------------------------------------
GODOT_BIN=""
if [ -n "${GODOT:-}" ]; then
  [ -x "$GODOT" ] && GODOT_BIN="$GODOT"
elif command -v godot >/dev/null 2>&1; then
  GODOT_BIN="$(command -v godot)"
else
  for candidate in \
    ./Godot_v4.7.2-stable_linux.x86_64 \
    ./Godot_v4.7.2-stable_macos.universal \
    "$HOME/Downloads/Godot_v4.7.2-stable_linux.x86_64" \
    "$HOME/tools/Godot_v4.7.2-stable_linux.x86_64" \
    /Applications/Godot.app/Contents/MacOS/Godot; do
    if [ -x "$candidate" ]; then GODOT_BIN="$candidate"; break; fi
  done
fi

if [ -z "$GODOT_BIN" ]; then
  die "Godot wasn't found, so nothing was built.

Postmark Valley needs Godot 4.7.2 stable, Standard build (not .NET):
  1. Download it from https://godotengine.org/download/archive/4.7.2-stable/
     (Linux: Godot_v4.7.2-stable_linux.x86_64.zip, macOS: the macos universal zip)
  2. Unzip it — there's no installer.
  3. Either put the Godot program on your PATH as 'godot', or tell this
     script where it is, for example:
       GODOT=~/Downloads/Godot_v4.7.2-stable_linux.x86_64 ./build.sh"
fi

VERSION="$("$GODOT_BIN" --version 2>/dev/null | head -n 1)"
say "Using Godot: $GODOT_BIN ($VERSION)"
case "$VERSION" in
  4.7.2*) ;;
  *) die "Wrong Godot version: $VERSION. This project is pinned to Godot 4.7.2 stable (see docs/engine-version.md). Download it from https://godotengine.org/download/archive/4.7.2-stable/ and point GODOT at it." ;;
esac

# --- Check export templates (only needed for building, not for the test) ----
if [ "$WANT" != "test" ]; then
  TEMPLATES=""
  for dir in \
    "$HOME/.local/share/godot/export_templates/4.7.2.stable" \
    "$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable"; do
    [ -d "$dir" ] && TEMPLATES="$dir" && break
  done
  if [ -z "$TEMPLATES" ]; then
    die "The Godot 4.7.2 export templates aren't installed, so the game can't be built yet.
(The autotest alone works without them: ./build.sh test)

To install them, either:
  - Open the project in Godot (godot --path . --editor), then
    Editor menu -> Manage Export Templates -> Download and Install, or
  - Download Godot_v4.7.2-stable_export_templates.tpz from
    https://godotengine.org/download/archive/4.7.2-stable/
    and install it from that same Manage Export Templates window.

Then run ./build.sh again."
  fi
fi

# --- Import assets (first run on a fresh clone generates the cache) ---------
say "Importing project assets..."
"$GODOT_BIN" --headless --path "$ROOT" --import >/dev/null 2>&1 || true

# --- Autotest ---------------------------------------------------------------
if [ "$WANT" = "all" ] || [ "$WANT" = "test" ]; then
  say "Running the autotest (200+ checks, about a minute)..."
  if ! "$GODOT_BIN" --headless --path "$ROOT" -- --autotest; then
    die "The autotest FAILED — see the AUTOTEST lines above. Nothing was built."
  fi
  say "Autotest passed."
  [ "$WANT" = "test" ] && exit 0
fi

# --- Build ------------------------------------------------------------------
build_one() {
  preset="$1"; out="$2"
  mkdir -p "$(dirname "$out")"
  say "Building $preset -> $out ..."
  if ! "$GODOT_BIN" --headless --path "$ROOT" --export-release "$preset" "$ROOT/$out"; then
    die "Building $preset failed — see Godot's messages above.
The usual cause is missing/mismatched export templates: they must be the
4.7.2 templates (Editor -> Manage Export Templates)."
  fi
  say "Built $out ($(du -h "$out" | cut -f1))"
}

case "$WANT" in
  all)     build_one "Windows Desktop" "builds/windows/postmark-valley.exe"
           build_one "Linux" "builds/linux/postmark-valley.x86_64" ;;
  windows) build_one "Windows Desktop" "builds/windows/postmark-valley.exe" ;;
  linux)   build_one "Linux" "builds/linux/postmark-valley.x86_64" ;;
  web)     build_one "Web" "builds/web/index.html"
           rm -f builds/web/*.import  # Godot import sidecars, not for hosting
           if command -v node >/dev/null 2>&1; then
             node deploy/stamp-web-version.mjs
           else
             say "Node isn't installed, so this web build has no version stamp."
             say "Install Node, then run:  node deploy/stamp-web-version.mjs"
           fi
           say "Play it locally:  python3 -m http.server -d builds/web 8000"
           say "then open http://localhost:8000 in a browser." ;;
  *) die "Unknown option '$WANT'. Use: ./build.sh [all|test|windows|linux|web]" ;;
esac

say ""
say "Done. The builds are in the builds/ folder:"
say "  Windows: builds/windows/postmark-valley.exe  (double-click to play)"
say "  Linux:   builds/linux/postmark-valley.x86_64 (run it from a terminal)"
say "  Web:     ./build.sh web  ->  builds/web/index.html (serve the folder)" 
