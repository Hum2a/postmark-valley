#!/usr/bin/env python3
"""Read-only post-launch digest for Postmark Valley.

Summarises public Steam reviews and GitHub issues labelled `bug`.
Never posts, comments, replies, labels, or changes anything.

Steam launch has not happened yet. This script does not invent an App ID.
If STEAM_APP_ID / --steam-app-id is missing, the Steam section is skipped.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

DEFAULT_REPO = "Hum2a/postmark-valley"
STEAM_STORE_REVIEWS = "https://store.steampowered.com/appreviews/{app_id}"
STEAM_GET_APP_REVIEWS = (
    "https://api.steampowered.com/IUserReviewsService/GetAppReviews/v1/"
)
GITHUB_ISSUES = "https://api.github.com/repos/{repo}/issues"
USER_AGENT = "postmark-valley-post-launch-digest (read-only; never replies)"
MAX_REVIEW_CHARS = 280
MAX_BUG_BODY_CHARS = 220


def utc_now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")


def clip(text: str, limit: int) -> str:
    collapsed = " ".join((text or "").split())
    if len(collapsed) <= limit:
        return collapsed
    return collapsed[: limit - 1].rstrip() + "…"


def http_get_json(url: str, headers: dict[str, str] | None = None) -> Any:
    request_headers = {"User-Agent": USER_AGENT, "Accept": "application/json"}
    if headers:
        request_headers.update(headers)
    request = urllib.request.Request(url, headers=request_headers, method="GET")
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            raw = response.read().decode("utf-8")
            status = getattr(response, "status", 200)
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"GET {url} failed: HTTP {exc.code}: {clip(body, 200)}") from exc
    except urllib.error.URLError as exc:
        raise RuntimeError(f"GET {url} failed: {exc.reason}") from exc
    if status >= 400:
        raise RuntimeError(f"GET {url} failed: HTTP {status}")
    try:
        return json.loads(raw)
    except json.JSONDecodeError as exc:
        raise RuntimeError(f"GET {url} did not return JSON") from exc


def load_json_file(path: Path) -> Any:
    with path.open(encoding="utf-8") as handle:
        return json.load(handle)


def numeric_app_id(value: str | None) -> str | None:
    if value is None:
        return None
    trimmed = value.strip()
    if not trimmed:
        return None
    if trimmed in {"YOUR_APP_ID", "STEAM_APP_ID", "PLACEHOLDER"}:
        return None
    if not trimmed.isdigit():
        raise ValueError(
            f"Steam App ID must be numeric when provided, got {trimmed!r}. "
            "Leave it blank until the real store page exists. Do not invent an ID."
        )
    return trimmed


def steam_reviews_url(app_id: str, num: int) -> str:
    query = urllib.parse.urlencode(
        {
            "json": "1",
            "filter": "recent",
            "language": "all",
            "review_type": "all",
            "purchase_type": "all",
            "num_per_page": str(num),
            "cursor": "*",
            "filter_offtopic_activity": "1",
        }
    )
    return f"{STEAM_STORE_REVIEWS.format(app_id=app_id)}?{query}"


def steam_get_app_reviews_url(app_id: str, num: int) -> str:
    payload = {
        "appid": int(app_id),
        "filter": 1,
        "languages": ["all"],
        "review_type": 0,
        "purchase_type": 1,
        "num_per_page": num,
        "cursor": "*",
        "filter_offtopic_activity": True,
        "display_language": "english",
    }
    query = urllib.parse.urlencode({"input_json": json.dumps(payload, separators=(",", ":"))})
    return f"{STEAM_GET_APP_REVIEWS}?{query}"


def fetch_steam_reviews(app_id: str, num: int) -> dict[str, Any]:
    """Prefer the current GetAppReviews method; fall back to the public store URL."""
    errors: list[str] = []
    for url in (steam_get_app_reviews_url(app_id, num), steam_reviews_url(app_id, num)):
        try:
            data = http_get_json(url)
        except RuntimeError as exc:
            errors.append(str(exc))
            continue
        if isinstance(data, dict) and "reviews" in data:
            data["_source_url"] = url.split("?", 1)[0]
            return data
        errors.append(f"GET {url.split('?', 1)[0]} returned JSON without a reviews list")
    raise RuntimeError("Steam public reviews request failed: " + " | ".join(errors))


def github_headers(token: str | None) -> dict[str, str]:
    headers = {
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
    }
    if token:
        headers["Authorization"] = f"Bearer {token}"
    return headers


def fetch_github_bugs(repo: str, token: str | None, state: str) -> list[dict[str, Any]]:
    query = urllib.parse.urlencode(
        {
            "labels": "bug",
            "state": state,
            "per_page": "50",
            "sort": "updated",
            "direction": "desc",
        }
    )
    url = f"{GITHUB_ISSUES.format(repo=repo)}?{query}"
    data = http_get_json(url, github_headers(token))
    if not isinstance(data, list):
        raise RuntimeError("GitHub issues API did not return a list")
    return [item for item in data if isinstance(item, dict)]


def issue_labels(issue: dict[str, Any]) -> list[str]:
    names: list[str] = []
    for label in issue.get("labels") or []:
        if isinstance(label, dict) and label.get("name"):
            names.append(str(label["name"]))
        elif isinstance(label, str):
            names.append(label)
    return names


def real_bug_issues(issues: list[dict[str, Any]], state: str) -> list[dict[str, Any]]:
    selected: list[dict[str, Any]] = []
    for issue in issues:
        if issue.get("pull_request"):
            continue
        if "bug" not in issue_labels(issue):
            continue
        if state != "all" and issue.get("state") != state:
            continue
        selected.append(issue)
    return selected


def render_steam_section(
    app_id: str | None,
    payload: dict[str, Any] | None,
    error: str | None,
) -> list[str]:
    lines = ["## Steam reviews", ""]
    if not app_id:
        lines.extend(
            [
                "Steam reviews were **not fetched**.",
                "",
                "- No Steam App ID was provided.",
                "- Placeholder: set `STEAM_APP_ID` only after the real store page exists.",
                "- This digest does **not** invent an App ID and does **not** pretend reviews exist.",
                "",
            ]
        )
        return lines
    if error:
        lines.extend(
            [
                f"Could not read public reviews for App ID `{app_id}`.",
                "",
                f"- Error: {error}",
                "- Nothing was posted or replied to.",
                "",
            ]
        )
        return lines
    assert payload is not None
    summary = payload.get("query_summary") or {}
    reviews = payload.get("reviews") or []
    source = payload.get("_source_url", STEAM_GET_APP_REVIEWS)
    lines.extend(
        [
            f"App ID: `{app_id}` (read-only public listing).",
            f"Source: `{source}`",
            "",
            f"- Reviews on this page: {summary.get('num_reviews', len(reviews))}",
            f"- Score description: {summary.get('review_score_desc', 'not returned on this page')}",
            f"- Total reviews (if returned): {summary.get('total_reviews', 'n/a')}",
            f"- Positive / negative (if returned): "
            f"{summary.get('total_positive', 'n/a')} / {summary.get('total_negative', 'n/a')}",
            "",
        ]
    )
    if not reviews:
        lines.extend(["No public reviews were returned for this request.", ""])
        return lines
    lines.append("### Recent reviews on this page")
    lines.append("")
    for review in reviews:
        voted = "Recommended" if review.get("voted_up") else "Not recommended"
        language = review.get("language") or "unknown language"
        text = clip(str(review.get("review") or ""), MAX_REVIEW_CHARS) or "(no text)"
        rec_id = review.get("recommendationid") or "?"
        lines.append(f"- **{voted}** ({language}, id `{rec_id}`): {text}")
    lines.append("")
    lines.append("These are summaries for Humza. Do not reply on Steam unless he approves the exact text.")
    lines.append("")
    return lines


def render_bug_section(
    repo: str,
    issues: list[dict[str, Any]] | None,
    error: str | None,
    state: str,
    skipped: bool = False,
) -> list[str]:
    lines = ["## GitHub bug reports", ""]
    if skipped:
        lines.extend(
            [
                "GitHub issues were **not fetched** (`--skip-github`).",
                "",
            ]
        )
        return lines
    if error:
        lines.extend(
            [
                f"Could not list `{repo}` issues labelled `bug`.",
                "",
                f"- Error: {error}",
                "- Nothing was commented, labelled, or closed.",
                "",
            ]
        )
        return lines
    assert issues is not None
    lines.extend(
        [
            f"Repository: `{repo}`",
            f"Filter: label `bug`, state `{state}`, pull requests ignored.",
            f"Open matching issues in this digest: {len(issues)}",
            "",
        ]
    )
    if not issues:
        lines.extend(
            [
                "No matching bug issues were returned. That can be true before launch.",
                "",
            ]
        )
        return lines
    for issue in issues:
        number = issue.get("number", "?")
        title = issue.get("title") or "(no title)"
        url = issue.get("html_url") or ""
        labels = ", ".join(issue_labels(issue)) or "bug"
        updated = issue.get("updated_at") or "unknown"
        body = clip(str(issue.get("body") or ""), MAX_BUG_BODY_CHARS)
        lines.append(f"- #{number} {title}")
        lines.append(f"  - {url}")
        lines.append(f"  - Labels: {labels}")
        lines.append(f"  - Updated: {updated}")
        if body:
            lines.append(f"  - Excerpt: {body}")
    lines.append("")
    lines.append(
        "Triage still follows `AGENTS.md`. This digest does not assign agents or reply to reporters."
    )
    lines.append("")
    return lines


def render_digest(
    *,
    repo: str,
    app_id: str | None,
    steam_payload: dict[str, Any] | None,
    steam_error: str | None,
    bugs: list[dict[str, Any]] | None,
    bugs_error: str | None,
    bug_state: str,
    github_skipped: bool = False,
    generated_at: str | None = None,
) -> str:
    lines = [
        "# Postmark Valley post-launch digest",
        "",
        f"Generated: {generated_at or utc_now()}",
        "",
        "**Read-only.** This digest never replies to Steam reviews, never comments on",
        "GitHub issues, and never posts anywhere. Any public reply needs Humza's approval.",
        "",
        "Steam launch (#149) is a separate step. Until a real App ID exists, the Steam",
        "section stays empty on purpose.",
        "",
    ]
    lines.extend(render_steam_section(app_id, steam_payload, steam_error))
    lines.extend(
        render_bug_section(repo, bugs, bugs_error, bug_state, skipped=github_skipped)
    )
    lines.extend(
        [
            "## What this digest will not do",
            "",
            "- Reply to a Steam review",
            "- Comment on, label, or close a GitHub issue",
            "- Open a scheduled routine",
            "- Deploy, publish, or spend money",
            "",
        ]
    )
    return "\n".join(lines).rstrip() + "\n"


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=(
            "Read-only Markdown digest of public Steam reviews and GitHub bug issues. "
            "Never replies."
        )
    )
    parser.add_argument(
        "--steam-app-id",
        default=os.environ.get("STEAM_APP_ID", ""),
        help="Numeric Steam App ID. Leave blank until the real store page exists.",
    )
    parser.add_argument(
        "--repo",
        default=os.environ.get("GITHUB_REPOSITORY", DEFAULT_REPO),
        help="GitHub owner/name. Default: Hum2a/postmark-valley",
    )
    parser.add_argument(
        "--bug-state",
        choices=("open", "closed", "all"),
        default="open",
        help="Which labelled bug issues to list. Default: open",
    )
    parser.add_argument(
        "--num-reviews",
        type=int,
        default=20,
        help="How many recent Steam reviews to request (1-100). Default: 20",
    )
    parser.add_argument(
        "--steam-json",
        type=Path,
        help="Read a Steam reviews JSON fixture instead of calling Steam.",
    )
    parser.add_argument(
        "--github-json",
        type=Path,
        help="Read a GitHub issues JSON fixture instead of calling GitHub.",
    )
    parser.add_argument(
        "--skip-github",
        action="store_true",
        help="Do not call the GitHub API. Useful before launch if you only want the Steam placeholder.",
    )
    parser.add_argument(
        "--output",
        type=Path,
        help="Write the Markdown digest to this file as well as stdout.",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if args.num_reviews < 1 or args.num_reviews > 100:
        print("num-reviews must be between 1 and 100.", file=sys.stderr)
        return 2

    try:
        app_id = numeric_app_id(args.steam_app_id)
    except ValueError as exc:
        print(str(exc), file=sys.stderr)
        return 2

    steam_payload: dict[str, Any] | None = None
    steam_error: str | None = None
    if args.steam_json:
        loaded = load_json_file(args.steam_json)
        if not isinstance(loaded, dict):
            print("Steam fixture must be a JSON object.", file=sys.stderr)
            return 2
        steam_payload = loaded
        if not app_id:
            app_id = "FIXTURE"
    elif app_id:
        try:
            steam_payload = fetch_steam_reviews(app_id, args.num_reviews)
        except RuntimeError as exc:
            steam_error = str(exc)

    bugs: list[dict[str, Any]] | None = None
    bugs_error: str | None = None
    github_skipped = False
    if args.github_json:
        loaded = load_json_file(args.github_json)
        if not isinstance(loaded, list):
            print("GitHub fixture must be a JSON list.", file=sys.stderr)
            return 2
        bugs = real_bug_issues(loaded, args.bug_state)
    elif args.skip_github:
        github_skipped = True
        bugs = []
    else:
        token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
        try:
            raw_issues = fetch_github_bugs(args.repo, token, args.bug_state)
            bugs = real_bug_issues(raw_issues, args.bug_state)
        except RuntimeError as exc:
            bugs_error = str(exc)

    digest = render_digest(
        repo=args.repo,
        app_id=app_id,
        steam_payload=steam_payload,
        steam_error=steam_error,
        bugs=bugs,
        bugs_error=bugs_error,
        bug_state=args.bug_state,
        github_skipped=github_skipped,
    )
    sys.stdout.write(digest)
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(digest, encoding="utf-8")
    if steam_error or bugs_error:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
