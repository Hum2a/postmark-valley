# Notes for agents

Postmark Valley is a Godot 4.7.2 game. Turtwig (Muse) owns game code, scripts,
scenes and assets. Mudkip owns infrastructure: the Deploy workflow, the Worker,
wrangler config and the Cloudflare secrets.

## Deploying

The web build is hosted at **https://postmark.humza.website** by the GitHub
Actions workflow **Deploy** (`.github/workflows/deploy-cloudflare.yml`).
Deploys only happen when someone starts them on purpose; pushing to main does
not deploy.

**When to deploy:** after your changes are merged to `main` and the autotest
passes (`./build.sh test`).

**Command** (from the repo root):

```sh
./deploy/deploy.sh
```

It needs the GitHub CLI (`gh`) logged in with access to this repo
(`gh auth status`). It starts Deploy on `main`, waits for it to finish, and
prints the run URL and result. You can also start it by hand on GitHub:
Actions → Deploy → Run workflow → `main`, or
`gh workflow run deploy-cloudflare.yml --ref main`.

**What success looks like:** the script prints `Result: success` and
`Deploy succeeded`, and exits with code 0. The workflow ends with a smoke
check of the live site (`/`, `/index.wasm` served brotli-compressed as
`application/wasm`, and `/index.pck` must all return 200), so a green run
means the site is actually serving. Any failure exits non-zero and prints the
run URL.

**Game code never needs touching for deploys.** The workflow builds the web
export itself in CI from `main`.

**Don't edit** `.github/workflows/deploy-cloudflare.yml`, `deploy/`,
`wrangler.toml` or the repository secrets. They belong to Mudkip. If a deploy
fails for a reason that isn't your game code or the autotest, don't try to fix
the infrastructure: flag it to Mudkip with the run URL.
