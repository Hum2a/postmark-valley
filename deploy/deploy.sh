#!/usr/bin/env bash
# Postmark Valley — one-command deploy of main to https://postmark.humza.website
#
# Usage:  ./deploy/deploy.sh
#
# Starts the "Deploy" workflow on main, waits for it to finish, prints the run
# URL and the result, and exits non-zero if anything fails.
# Needs the GitHub CLI (gh), logged in with access to Hum2a/postmark-valley
# (check with: gh auth status). It does not build or upload anything locally.
set -euo pipefail

REPO="Hum2a/postmark-valley"
WORKFLOW="deploy-cloudflare.yml"
REF="main"

die() { printf '\nDeploy failed: %s\n' "$*" >&2; exit 1; }

command -v gh >/dev/null 2>&1 || die "the GitHub CLI (gh) isn't installed. See https://cli.github.com/"
gh auth status >/dev/null 2>&1 || die "gh isn't logged in. Run: gh auth login"

echo "Starting Deploy on ${REF}..."
started_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
gh workflow run "$WORKFLOW" --repo "$REPO" --ref "$REF" \
  || die "could not start the Deploy workflow (is it on main, and does gh have Actions access?)"

# Find the run this command just started (newest dispatch run on main created after we started).
run_id=""
for _ in $(seq 1 30); do
  sleep 3
  run_id="$(gh run list --repo "$REPO" --workflow "$WORKFLOW" --branch "$REF" --event workflow_dispatch \
    --limit 5 --json databaseId,createdAt \
    --jq "[.[] | select(.createdAt >= \"$started_at\")] | sort_by(.createdAt) | last | .databaseId // empty" 2>/dev/null || true)"
  [ -n "$run_id" ] && break
done
[ -n "$run_id" ] || die "the workflow was started, but its run didn't show up within 90 seconds. Check: gh run list --repo $REPO --workflow $WORKFLOW"

run_url="$(gh run view "$run_id" --repo "$REPO" --json url --jq .url)"
echo "Run: $run_url"
echo "Waiting for it to finish (usually a few minutes)..."

watch_ok=0
gh run watch "$run_id" --repo "$REPO" --exit-status --interval 10 >/dev/null || watch_ok=$?

conclusion="$(gh run view "$run_id" --repo "$REPO" --json conclusion --jq .conclusion)"
echo ""
echo "Deploy run: $run_url"
echo "Result:     ${conclusion:-unknown}"
if [ "$watch_ok" -ne 0 ] || [ "$conclusion" != "success" ]; then
  echo "The deploy did NOT succeed. See the failing step in the run above, and flag it to Mudkip if it is about the workflow, Worker, wrangler or secrets." >&2
  exit 1
fi
echo "Deploy succeeded: https://postmark.humza.website is serving the latest main."
