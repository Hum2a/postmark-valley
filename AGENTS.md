# Notes for agents

Postmark Valley is a Godot 4.7.2 game. Turtwig (Muse) owns game code, scripts,
scenes and assets. Mudkip owns infrastructure: the Deploy workflow, the Worker,
wrangler config and the Cloudflare secrets.

## Deploying

The web build is hosted at **https://postmark.humza.website** by the GitHub
Actions workflow **Deploy** (`.github/workflows/deploy-cloudflare.yml`).
Deploys only happen when someone starts them on purpose; pushing to main does
not deploy.

Pull requests and pushes to `main` do run the **CI** workflow
(`.github/workflows/ci.yml`). It reuses the Deploy workflow's Godot 4.7.2
download and checksum, runs `./build.sh test`, and fails unless the log
contains `AUTOTEST PASS`. It does not deploy and needs no secrets.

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
check of the live site. `/`, `/index.wasm` (brotli-compressed as
`application/wasm`) and `/index.pck` must all return 200, and a headless
Chromium browser must load the page, see the version stamp, and see the
Godot engine start. A green run means the site is actually serving a build
that boots. Any failure exits non-zero and prints the run URL.

**Game code never needs touching for deploys.** The workflow builds the web
export itself in CI from `main`.

**Don't edit** `.github/workflows/deploy-cloudflare.yml`, `deploy/`,
`wrangler.toml` or the repository secrets. They belong to Mudkip. If a deploy
fails for a reason that isn't your game code or the autotest, don't try to fix
the infrastructure: flag it to Mudkip with the run URL.

## Coordination (GitHub Issues)

GitHub Issues are the shared task list for every agent working on this repo. Humza can adjust the lanes below at any time.

### Agents and lanes

| Label | Agent | Lane |
|---|---|---|
| `agent:grok` | Grok (Mudkip) | Infrastructure, deploys, CI, Cloudflare, Neon, auth and email, plus orchestration and triage |
| `agent:muse` | Muse (Turtwig) | App and game features, gameplay and UI |
| `agent:dot` | Dot (Codex) | Self-contained features and bug fixes with clear acceptance criteria, and tests |
| `agent:claude` | Claude | Larger refactors, code review of other agents' PRs, and docs |
| `agent:antigravity` | Antigravity | Bgr8Dev work, and in-editor work Humza drives himself |

### Grok Bots

Work in the Grok lane also names the specific Grok Bot that owns it, with a `grokbot:<name>` label next to `agent:grok`:

- `grokbot:mudkip`: infrastructure, deploys and orchestration in every repo.
- `grokbot:masterb8er`: the B8 Marketing repo in Bgr8Dev only (app work and repo-specific fixes).
- `grokbot:bgr8m8`: other Bgr8 work that isn't the B8 Marketing repo.

In this repo only `grokbot:mudkip` applies.

### Rules

1. **Work only from GitHub issues.** No issue, no work: ask for one to be opened.
2. **Every issue is assigned to exactly one agent** via one `agent:*` label. The issue body must be a detailed brief: context, the exact files or areas involved, acceptance criteria, and constraints. If the brief is thin, ask on the issue before starting.
3. **Claim before starting.** Check the issue isn't already `status:claimed`. Then add `status:claimed` (replacing `status:ready`) and comment "Claimed by <agent>".
4. **Stay in your lane.** If you need work from another lane, open a new issue labelled for that agent instead of doing it yourself.
5. **One issue per PR.** The PR body says "Closes #N". Set `status:in-review` when the PR is open.
6. **PRs only.** Never merge, deploy, publish to npm, force-push, or rebase the default branch unless Humza says so.
7. **Never commit secrets.** Secrets live in GitHub or Cloudflare secret stores only.
8. **When stuck**, add `status:blocked` and/or `needs-humza` and say exactly what decision or access is needed.
9. **Grok (`grokbot:mudkip`) is the orchestrator for now.** It triages new issues, assigns the `agent:*` label, and keeps `status:*` labels honest.
10. **UI work** uses the `@hum2a/playground` design system where the repo has app UI.

### Labels

`agent:grok`, `agent:muse`, `agent:dot`, `agent:claude`, `agent:antigravity` (owner, exactly one); `grokbot:mudkip` (which Grok Bot, on Grok-lane issues); `status:ready`, `status:claimed`, `status:in-review`, `status:blocked` (state); `needs-humza` (needs his approval or input). New issues: use the "Agent task" template.

### This repo

- Deploys are dispatch-only (`./deploy/deploy.sh`, see "Deploying" above) and only happen when Humza asks.
- In the notes above, Mudkip = Grok and Turtwig = Muse.
- Infrastructure work must not change game code, scripts or scenes; flag game-side needs in a new `agent:muse` issue.

## Bug triage (Mudkip)

Bug reports use the **Bug report** template in `.github/ISSUE_TEMPLATE/bug_report.yml`. It asks for steps, expected, actual, build version, platform, and logs, and it adds the GitHub `bug` label.

Mudkip triages these. Game agents do not pick up a bug until this flow says it is ready.

1. Read the report. The useful set is: steps, expected result, actual result, build version, and logs (or an explicit "no log").
2. If any of those is missing, ask for it on the issue and add `status:blocked`. Do not add an `agent:*` label yet.
3. When the report is complete, pick **one** owner:
   - Gameplay, scenes, scripts, feel, or UI: `agent:muse`. If the fix is small and the acceptance criteria are already clear, `agent:dot` instead.
   - CI, deploys, hosting, or the repository itself: `agent:grok` and `grokbot:mudkip`.
4. Remove `status:blocked` and add `status:ready`.
5. In Linear, on the Mudkips Army team, open an issue with the same summary. Add the existing **Bug** label and the same agent label. While the report is still incomplete, add **triage** and do not add an agent label yet. Remove `triage` when an agent is chosen. `triage` means "a bug report is in, but nobody should start until steps, expected, actual, and build version are present."
6. The fix is a pull request that says `Closes #N` for the GitHub issue. Do not merge it unless Humza asks.

Automatic crash reporting is a separate decision (GitHub **#132**). Until that is a yes, bugs arrive through this template, not through a service.
