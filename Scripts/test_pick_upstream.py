#!/usr/bin/env python3
# Copyright (C) 2026 Larchcast contributors. AGPL-3.0-or-later.
"""Tests for Scripts/pick_upstream.py."""
from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import pick_upstream as pu


def run(args: list[str], cwd: Path, check: bool = True) -> subprocess.CompletedProcess[str]:
    result = subprocess.run(args, cwd=cwd, text=True, capture_output=True)
    if check and result.returncode != 0:
        raise AssertionError(f"{' '.join(args)} failed: {result.stderr}")
    return result


def init_repo(path: Path) -> None:
    path.mkdir()
    run(["git", "init", "-b", "main"], path)
    run(["git", "config", "user.email", "test@example.com"], path)
    run(["git", "config", "user.name", "Test"], path)


def commit(path: Path, filename: str, content: str, message: str) -> str:
    (path / filename).write_text(content, encoding="utf-8")
    run(["git", "add", filename], path)
    run(["git", "commit", "-m", message], path)
    return run(["git", "rev-parse", "HEAD"], path).stdout.strip()


class ParseTests(unittest.TestCase):
    def test_extract_json_array_handles_fences(self) -> None:
        value = pu.extract_json_array(
            'Here is the answer:\n```json\n[{"sha":"abc","decision":"pick","reason":"ok"}]\n```\n'
        )
        self.assertEqual(value[0]["decision"], "pick")

    def test_parse_decisions_matches_short_sha(self) -> None:
        commits = [
            {"sha": "a" * 40, "subject": "one"},
            {"sha": "b" * 40, "subject": "two"},
        ]
        decisions = pu.parse_decisions(
            json.dumps(
                [
                    {"sha": "aaaaaaaa", "decision": "pick", "reason": "keep"},
                    {"sha": "bbbbbbbb", "decision": "ignore", "reason": "drop"},
                ]
            ),
            commits,
        )
        self.assertEqual(decisions["a" * 40]["decision"], "pick")
        self.assertEqual(decisions["b" * 40]["decision"], "ignore")

    def test_parse_decisions_rejects_missing_commit(self) -> None:
        commits = [{"sha": "a" * 40}, {"sha": "b" * 40}]
        with self.assertRaises(pu.PickError):
            pu.parse_decisions(
                json.dumps([{"sha": "a" * 40, "decision": "pick", "reason": "keep"}]),
                commits,
            )

    def test_ignore_matching(self) -> None:
        entries = [("deadbeef" * 5, "known bad")]
        self.assertEqual(pu.ignored_reason("deadbeef" * 5, entries), "known bad")
        self.assertIsNone(pu.ignored_reason("cafebabe" * 5, entries))


class IntegrationTests(unittest.TestCase):
    def test_picks_useful_commit_and_records_ignore(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            upstream = root / "upstream"
            fork = root / "fork"
            init_repo(upstream)
            base = commit(upstream, "base.txt", "base\n", "base")
            ignored_sha = commit(upstream, "removed.txt", "removed\n", "Remove Raycast extension support")
            picked_sha = commit(upstream, "picked.txt", "picked\n", "Keep palette text level")
            later_ignore_sha = commit(upstream, "native.txt", "native\n", "Add native extension host")

            init_repo(fork)
            run(["git", "remote", "add", "upstream", str(upstream)], fork)
            run(["git", "fetch", "upstream"], fork)
            run(["git", "reset", "--hard", base], fork)
            scripts = fork / "Scripts"
            scripts.mkdir()
            (scripts / "upstream-ignore.txt").write_text(
                "# ignored\n"
                f"{ignored_sha} Removes Raycast extension support; Larchcast keeps the JS runtime.\n",
                encoding="utf-8",
            )
            (scripts / "upstream-state.txt").write_text(f"# state\n{base}\n", encoding="utf-8")
            run(["git", "add", "Scripts"], fork)
            run(["git", "commit", "-m", "test bookkeeping"], fork)

            fake_ai = root / "fake_ai.py"
            fake_ai.write_text(
                "#!/usr/bin/env python3\n"
                "import json, sys\n"
                "sys.stdin.read()\n"
                "print(json.dumps([\n"
                f"  {{\"sha\": \"{picked_sha[:12]}\", \"decision\": \"pick\", \"reason\": \"safe feature\"}},\n"
                f"  {{\"sha\": \"{later_ignore_sha[:12]}\", \"decision\": \"ignore\", \"reason\": \"native host only\"}}\n"
                "]))\n",
                encoding="utf-8",
            )
            env = os.environ.copy()
            env["UPSTREAM_AI_CMD"] = f"{sys.executable} {fake_ai}"
            script = Path(__file__).with_name("pick_upstream.py")
            result = subprocess.run(
                [sys.executable, str(script)],
                cwd=fork,
                env=env,
                text=True,
                capture_output=True,
            )
            self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
            message = run(["git", "log", "-1", "--format=%B"], fork).stdout
            self.assertIn("Keep palette text level", message)
            self.assertIn(f"(cherry picked from commit {picked_sha})", message)
            self.assertTrue((fork / "picked.txt").is_file())
            ignore_text = (scripts / "upstream-ignore.txt").read_text(encoding="utf-8")
            self.assertIn(ignored_sha, ignore_text)
            self.assertEqual(ignore_text.count(later_ignore_sha), 1)
            self.assertIn("native host only", ignore_text)
            self.assertIn(later_ignore_sha, (scripts / "upstream-state.txt").read_text(encoding="utf-8"))

            # Replaying the same range must skip the already-picked commit and not duplicate ignores.
            run(["git", "add", "Scripts"], fork)
            run(["git", "commit", "-m", "record triage"], fork)
            (scripts / "upstream-state.txt").write_text(f"# state\n{base}\n", encoding="utf-8")
            run(["git", "add", "Scripts"], fork)
            run(["git", "commit", "-m", "reset state for replay"], fork)
            before = run(["git", "rev-parse", "HEAD"], fork).stdout.strip()
            result = subprocess.run(
                [sys.executable, str(script)],
                cwd=fork,
                env=env,
                text=True,
                capture_output=True,
            )
            self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
            self.assertEqual(run(["git", "rev-parse", "HEAD"], fork).stdout.strip(), before)
            ignore_text = (scripts / "upstream-ignore.txt").read_text(encoding="utf-8")
            self.assertEqual(ignore_text.count(later_ignore_sha), 1)


if __name__ == "__main__":
    unittest.main()
