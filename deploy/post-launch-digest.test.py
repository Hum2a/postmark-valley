#!/usr/bin/env python3
"""Fixture tests for the read-only post-launch digest. No network required."""

from __future__ import annotations

import importlib.util
import io
import sys
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location(
    "post_launch_digest", HERE / "post-launch-digest.py"
)
assert SPEC and SPEC.loader
digest = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(digest)

STEAM_FIXTURE = HERE / "fixtures" / "steam-appreviews-sample.json"
GITHUB_FIXTURE = HERE / "fixtures" / "github-bug-issues-sample.json"


class DigestTests(unittest.TestCase):
    def run_digest(self, argv: list[str]) -> tuple[int, str, str]:
        stdout = io.StringIO()
        stderr = io.StringIO()
        with redirect_stdout(stdout), redirect_stderr(stderr):
            code = digest.main(argv)
        return code, stdout.getvalue(), stderr.getvalue()

    def test_placeholder_skips_steam_and_never_invents_reviews(self) -> None:
        code, out, err = self.run_digest(
            ["--skip-github", "--steam-app-id", "", "--repo", "Hum2a/postmark-valley"]
        )
        self.assertEqual(code, 0, err)
        self.assertIn("Read-only", out)
        self.assertIn("never replies", out)
        self.assertIn("Steam reviews were **not fetched**", out)
        self.assertIn("does **not** invent an App ID", out)
        self.assertIn("GitHub issues were **not fetched**", out)
        self.assertNotIn("Recommended", out)
        self.assertNotIn("FIXTURE review", out)

    def test_placeholder_tokens_are_treated_as_missing(self) -> None:
        self.assertIsNone(digest.numeric_app_id("YOUR_APP_ID"))
        self.assertIsNone(digest.numeric_app_id("PLACEHOLDER"))
        self.assertIsNone(digest.numeric_app_id(""))

    def test_non_numeric_app_id_is_rejected(self) -> None:
        code, _out, err = self.run_digest(
            ["--skip-github", "--steam-app-id", "not-an-id"]
        )
        self.assertEqual(code, 2)
        self.assertIn("must be numeric", err)
        self.assertIn("Do not invent an ID", err)

    def test_fixture_digest_summarises_reviews_and_open_bugs(self) -> None:
        code, out, err = self.run_digest(
            [
                "--steam-json",
                str(STEAM_FIXTURE),
                "--github-json",
                str(GITHUB_FIXTURE),
                "--steam-app-id",
                "",
            ]
        )
        self.assertEqual(code, 0, err)
        self.assertIn("FIXTURE review: the bike felt gentle", out)
        self.assertIn("Not recommended", out)
        self.assertIn("#9001", out)
        self.assertIn("pause menu missing on hill", out)
        self.assertNotIn("#9002", out)
        self.assertNotIn("#9003", out)
        self.assertIn("never replies", out)
        self.assertIn("Do not reply on Steam unless he approves", out)

    def test_github_fixture_filters_pull_requests(self) -> None:
        issues = digest.load_json_file(GITHUB_FIXTURE)
        selected = digest.real_bug_issues(issues, "open")
        numbers = [item["number"] for item in selected]
        self.assertEqual(numbers, [9001])


if __name__ == "__main__":
    unittest.main()
