#!/usr/bin/env bash
# One command to make a playtest zip for testers.
#
#   ./deploy/playtest.sh
#
# Builds the Windows game, writes a README (controls and how to send
# feedback), and zips them together under builds/playtest/. It does not
# upload anything and does not publish a release.
#
# Optional, only when you mean to put the zip on GitHub as a private draft
# (still not public until someone presses Publish):
#
#   ./deploy/playtest.sh --draft
#
# That needs the GitHub CLI (`gh`) logged in. This script never publishes.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$(pwd)"

DRAFT=0
if [ "${1:-}" = "--draft" ]; then
  DRAFT=1
elif [ -n "${1:-}" ]; then
  printf 'Unknown option %s\nUsage: ./deploy/playtest.sh [--draft]\n' "$1" >&2
  exit 2
fi

say() { printf '%s\n' "$*"; }
die() { printf '\n%s\n' "$*" >&2; exit 1; }

VERSION="$(sed -n 's/^config\/version="\([^"]*\)".*/\1/p' project.godot | head -n 1)"
if [ -z "$VERSION" ]; then
  VERSION="unset"
fi
case "$VERSION" in
  *[!A-Za-z0-9._+-]*) die "The project version '$VERSION' has characters that cannot go in a file name." ;;
esac

COMMIT="$(git rev-parse --short=12 HEAD 2>/dev/null || true)"
[ -n "$COMMIT" ] || COMMIT="unknown"
DATE="$(date -u +%Y-%m-%d)"
STAMP="${VERSION}-${COMMIT}"

say "Building the Windows game (Godot 4.7.2)..."
./build.sh windows

EXE="builds/windows/postmark-valley.exe"
[ -f "$EXE" ] || die "The Windows build did not produce $EXE."

STAGE="builds/playtest/stage"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp "$EXE" "$STAGE/postmark-valley.exe"
PLAYTEST_VERSION="$VERSION" PLAYTEST_COMMIT="$COMMIT" PLAYTEST_DATE="$DATE" \
  awk '{
    gsub(/@VERSION@/, ENVIRON["PLAYTEST_VERSION"])
    gsub(/@COMMIT@/, ENVIRON["PLAYTEST_COMMIT"])
    gsub(/@DATE@/, ENVIRON["PLAYTEST_DATE"])
    print
  }' deploy/playtest-readme.txt > "$STAGE/README.txt"

ZIP="builds/playtest/postmark-valley-playtest-${STAMP}.zip"
rm -f "$ZIP"
(
  cd "$STAGE"
  zip -q -r "$ROOT/$ZIP" postmark-valley.exe README.txt
)
rm -rf "$STAGE"

unzip -l "$ZIP" | grep -q "postmark-valley.exe" || die "The zip is missing the exe."
unzip -l "$ZIP" | grep -q "README.txt" || die "The zip is missing the README."

say ""
say "Playtest zip: $ZIP"
say "Send that file to testers. It is not uploaded anywhere."

if [ "$DRAFT" -eq 1 ]; then
  command -v gh >/dev/null 2>&1 || die "gh (GitHub CLI) is not installed, so no draft release was created. The zip above is still ready."
  TAG="playtest-${STAMP}"
  NOTES="$(mktemp)"
  PLAYTEST_VERSION="$VERSION" PLAYTEST_COMMIT="$COMMIT" PLAYTEST_DATE="$DATE" \
    awk '{
      gsub(/@VERSION@/, ENVIRON["PLAYTEST_VERSION"])
      gsub(/@COMMIT@/, ENVIRON["PLAYTEST_COMMIT"])
      gsub(/@DATE@/, ENVIRON["PLAYTEST_DATE"])
      print
    }' deploy/playtest-readme.txt > "$NOTES"
  say "Creating a GitHub draft release $TAG (not published)..."
  gh release create "$TAG" "$ZIP" \
    --draft \
    --title "Playtest ${VERSION} (${COMMIT})" \
    --notes-file "$NOTES"
  rm -f "$NOTES"
  say "Draft only. It stays hidden until someone presses Publish on GitHub."
fi
