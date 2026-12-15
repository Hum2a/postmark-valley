# Release archive and backups

Every released build, and the source tag it was built from, stays in this
GitHub repository. GitHub is the free store. This does not add a paid
bucket, a second host, or a new account.

## Where things live

| What | Where | Who can see it |
|---|---|---|
| Source for a release | A git tag on `Hum2a/postmark-valley`, named `v` plus the version, for example `v0.3.0` | Anyone who can see the repo. The tag points at the exact commit. |
| The built game | A **draft** GitHub Release on the same tag, with the Windows and Linux zips attached | People with access to the repo, until Humza presses Publish |
| This note | `docs/release-archive.md` | In the repo |

GitHub keeps release assets for a public repository at no charge. One file
can be up to 2 GB. A Postmark Valley desktop build is far smaller than that.

Playtest zips are a different pile. `./deploy/playtest.sh --draft` uses a
`playtest-…` tag. Those drafts are for testers. They are not the release
archive. Do not reuse a playtest tag as a version tag.

## What is not in place yet

[MUD-171](https://linear.app/mudkips-army/issue/MUD-171/game-version-numbers-and-release-tags)
is marked Done, but on `main` today:

- `project.godot` has no `config/version` line.
- There is no workflow that builds a release when a `v*` tag is pushed.

Until that line and that workflow exist, a release archive is created by
hand, as a draft, with the steps below. This file does not invent a version
number to hide the gap.

## How to archive a release

From a clean checkout of the commit you are shipping, with Godot 4.7.2 and
the matching export templates installed:

```sh
./build.sh test
./build.sh windows
./build.sh linux
```

`./build.sh test` must print `AUTOTEST PASS` before you zip anything.

Zip each build. The names should include the version and the commit:

```sh
VER=unset   # replace with config/version once that line exists
COMMIT=$(git rev-parse --short HEAD)
mkdir -p builds/release
zip -j "builds/release/postmark-valley-${VER}-${COMMIT}-windows.zip" \
  builds/windows/postmark-valley.exe builds/windows/postmark-valley.console.exe
zip -j "builds/release/postmark-valley-${VER}-${COMMIT}-linux.zip" \
  builds/linux/postmark-valley.x86_64
```

`postmark-valley.console.exe` is only there when the Windows export wrote
it. If it is missing, leave it out of the zip.

Create a **draft** release. A draft is not public. This command does not
press Publish:

```sh
git tag "v${VER}"
git push origin "v${VER}"
gh release create "v${VER}" \
  --draft \
  --title "v${VER}" \
  --notes "Source tag v${VER} at ${COMMIT}. Windows and Linux builds from that commit." \
  "builds/release/postmark-valley-${VER}-${COMMIT}-windows.zip" \
  "builds/release/postmark-valley-${VER}-${COMMIT}-linux.zip"
```

Publishing the release, or deploying the web build, still waits for Humza.

The web build is not part of this zip. It is rebuilt from the same commit
by the Deploy workflow when Humza asks for a deploy. The git tag is what
makes that rebuild possible.

## Backups

GitHub holds two copies of a release:

- the tag and the commit history (the source)
- the draft or published Release assets (the built files)

That is the free backup. There is no second cloud copy, because a second
host would be a new service. After a release is published, download the two
zips once onto a disk Humza already owns. That covers GitHub being
unavailable. It does not need a new account.

A CI artifact kept for a few days, so someone can try a pull request, is
not this archive. The archive is the git tag plus the draft Release assets.
