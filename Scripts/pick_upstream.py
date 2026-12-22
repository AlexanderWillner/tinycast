#!/usr/bin/env python3
# Copyright (C) 2026 Larchcast contributors. AGPL-3.0-or-later.
"""Triage new upstream Tinycast commits with an AI and cherry-pick the useful ones."""
from __future__ import annotations

import argparse
import json
import os
import re
import shlex
import subprocess
import sys
from pathlib import Path

IGNORE_FILE = Path("Scripts/upstream-ignore.txt")
STATE_FILE = Path("Scripts/upstream-state.txt")
AI_CMD_ENV = "UPSTREAM_AI_CMD"
DEFAULT_AI_CMD = (
    "pi --print --no-tools --no-session --no-context-files --no-skills "
    "--no-prompt-templates --no-extensions --no-approve"
)
BATCH_SIZE = 20
MAX_FILES = 60
MAX_BODY_CHARS = 1200


class PickError(Exception):
    pass


def git(repo: Path, *args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    result = subprocess.run(
        ["git", "-C", str(repo), *args],
        text=True,
        capture_output=True,
    )
    if check and result.returncode != 0:
        detail = result.stderr.strip() or result.stdout.strip()
        raise PickError(f"git {' '.join(args)} failed: {detail}")
    return result


def repo_root() -> Path:
    result = subprocess.run(
        ["git", "rev-parse", "--show-toplevel"],
        text=True,
        capture_output=True,
    )
    if result.returncode != 0:
        raise PickError("not inside a git repository")
    return Path(result.stdout.strip())


def ensure_upstream_remote(repo: Path) -> None:
    remotes = git(repo, "remote").stdout.split()
    if "upstream" in remotes:
        return
    url = os.environ.get("UPSTREAM_URL", "").strip()
    if not url:
        try:
            result = subprocess.run(
                ["gh", "repo", "view", "--json", "parent", "--jq", ".parent.url"],
                cwd=str(repo),
                text=True,
                capture_output=True,
            )
        except FileNotFoundError:
            result = None
        if result is not None and result.returncode == 0:
            url = result.stdout.strip()
            if url and not url.endswith(".git"):
                url += ".git"
    if not url:
        raise PickError(
            "upstream remote missing; run `git remote add upstream <url>` or set UPSTREAM_URL"
        )
    git(repo, "remote", "add", "upstream", url)
    print(f"Added upstream remote: {url}")


def load_ignore_entries(path: Path) -> list[tuple[str, str]]:
    if not path.exists():
        return []
    entries = []
    for line in path.read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        parts = stripped.split(None, 1)
        entries.append((parts[0].lower(), parts[1] if len(parts) > 1 else ""))
    return entries


def ignored_reason(sha: str, entries: list[tuple[str, str]]) -> str | None:
    for entry_sha, reason in entries:
        if len(entry_sha) < 7 or len(sha) < 7:
            continue
        if sha.startswith(entry_sha) or entry_sha.startswith(sha):
            return reason
    return None


def append_ignore_entry(path: Path, sha: str, reason: str) -> bool:
    entries = load_ignore_entries(path)
    if ignored_reason(sha, entries) is not None:
        return False
    reason = " ".join(reason.split()) or "No reason given"
    path.parent.mkdir(parents=True, exist_ok=True)
    header = (
        "# Upstream commits `just pick-upstream` must never propose.\n"
        "# One per line: <sha> <reason>\n"
    )
    current = path.read_text(encoding="utf-8") if path.exists() else header
    if current and not current.endswith("\n"):
        current += "\n"
    path.write_text(f"{current}{sha} {reason}\n", encoding="utf-8")
    return True


def read_state(path: Path) -> str | None:
    if not path.exists():
        return None
    for line in path.read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if stripped and not stripped.startswith("#"):
            return stripped.split()[0].lower()
    return None


def write_state(path: Path, sha: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(
        "# Last upstream commit triaged by `just pick-upstream`. Do not edit by hand.\n"
        f"{sha}\n",
        encoding="utf-8",
    )


def check_clean(repo: Path) -> None:
    if git(repo, "rev-parse", "--verify", "--quiet", "CHERRY_PICK_HEAD", check=False).returncode == 0:
        raise PickError(
            "a cherry-pick is already in progress; resolve it and run `git cherry-pick --continue` first"
        )
    status = git(repo, "status", "--porcelain").stdout.strip()
    if status:
        raise PickError("worktree is not clean; commit or discard local changes first")
    branch = git(repo, "branch", "--show-current").stdout.strip()
    if branch != "main":
        raise PickError(f"pick-upstream must run on main, currently on '{branch or 'detached HEAD'}'")


def commit_details(repo: Path, sha: str) -> dict:
    raw = git(
        repo,
        "show",
        "-s",
        "--format=%an%x00%ae%x00%aI%x00%s%x00%b",
        sha,
    ).stdout
    parts = raw.split("\x00", 4)
    if len(parts) != 5:
        raise PickError(f"could not parse commit metadata for {sha}")
    author, email, date, subject, body = parts
    files_raw = git(repo, "show", "--name-status", "--format=", sha).stdout
    files = [line.strip() for line in files_raw.splitlines() if line.strip()]
    body = body.strip()
    if len(body) > MAX_BODY_CHARS:
        body = body[:MAX_BODY_CHARS] + "\n... truncated"
    return {
        "sha": sha,
        "author": author,
        "email": email,
        "date": date,
        "subject": subject,
        "body": body,
        "files": files[:MAX_FILES],
        "files_truncated": max(0, len(files) - MAX_FILES),
    }


def pending_commits(repo: Path, start: str, end: str) -> list[dict]:
    shas = git(repo, "rev-list", "--reverse", f"{start}..{end}").stdout.split()
    return [commit_details(repo, sha) for sha in shas]


def already_picked(repo: Path, sha: str) -> bool:
    pattern = f"(cherry picked from commit {sha})"
    result = git(
        repo,
        "log",
        "--fixed-strings",
        f"--grep={pattern}",
        "HEAD",
        "--format=%H",
        check=False,
    )
    return result.returncode == 0 and bool(result.stdout.strip())


def build_prompt(commits: list[dict]) -> str:
    return f"""You triage new commits from upstream Tinycast for the Larchcast fork.

Context:
- Larchcast is a rebranded fork of Tinycast. It keeps its own name, bundle ids, website and icon.
- Larchcast keeps the JavaScriptCore Raycast extension runtime and Raycast compatibility.
  Upstream removed Raycast extension support and replaced it with a native extension host.
- Larchcast has iCloud Sync, currency conversion and the flight tracker disabled.
- Upstream reorganized Xcode folders and local Swift packages; Larchcast still uses its existing
  XcodeGen project layout.

Classify every candidate commit:
- "pick": a self-contained fix or feature that can be cherry-picked or adapted to Larchcast's
  existing structure without pulling in excluded upstream architecture.
- "ignore": removes or replaces the Raycast JS extension runtime, touches legacy Raycast data,
  migrations or native extension host internals; reworks the Xcode project, Swift packages, tests
  tree or upstream website; depends on excluded architecture; or is only meaningful for upstream's
  removed/disabled features. Prefer ignore when a port would be architectural or very large.

Return ONLY a JSON array with one object per commit, exactly in this shape:
[{{"sha": "<full sha>", "decision": "pick" | "ignore", "reason": "short reason"}}]
Do not omit commits, do not add markdown or commentary.

Commits:
{json.dumps(commits, ensure_ascii=False, indent=2)}
"""


def extract_json_array(text: str) -> list:
    cleaned = text.strip()
    cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned, flags=re.IGNORECASE)
    cleaned = re.sub(r"\s*```$", "", cleaned)
    start = cleaned.find("[")
    end = cleaned.rfind("]")
    if start == -1 or end == -1 or end < start:
        raise PickError(f"AI response contains no JSON array: {text[:500]}")
    try:
        value = json.loads(cleaned[start : end + 1])
    except json.JSONDecodeError as error:
        raise PickError(f"AI response is not valid JSON: {error}: {text[:500]}") from error
    if not isinstance(value, list):
        raise PickError("AI response JSON must be an array")
    return value


def parse_decisions(text: str, commits: list[dict]) -> dict[str, dict]:
    candidates = {commit["sha"]: commit for commit in commits}
    decisions: dict[str, dict] = {}
    for item in extract_json_array(text):
        if not isinstance(item, dict):
            raise PickError("AI response item is not an object")
        raw_sha = str(item.get("sha", "")).strip().lower()
        if not raw_sha:
            raise PickError("AI response item has no sha")
        matches = [sha for sha in candidates if sha.startswith(raw_sha)]
        if len(matches) != 1:
            raise PickError(f"AI response names an unknown or ambiguous commit: {raw_sha}")
        sha = matches[0]
        decision = str(item.get("decision", "")).strip().lower()
        if decision not in {"pick", "ignore"}:
            raise PickError(f"invalid decision for {sha}: {decision!r}")
        reason = " ".join(str(item.get("reason", "")).split()) or "No reason given"
        decisions[sha] = {"decision": decision, "reason": reason}
    missing = [sha for sha in candidates if sha not in decisions]
    if missing:
        raise PickError(f"AI response omitted commits: {', '.join(missing)}")
    extra = [sha for sha in decisions if sha not in candidates]
    if extra:
        raise PickError(f"AI response returned unexpected commits: {', '.join(extra)}")
    return decisions


def classify(repo: Path, commits: list[dict]) -> dict[str, dict]:
    command = os.environ.get(AI_CMD_ENV, DEFAULT_AI_CMD)
    argv = shlex.split(command)
    if not argv:
        raise PickError(f"{AI_CMD_ENV} is empty")
    decisions: dict[str, dict] = {}
    for index in range(0, len(commits), BATCH_SIZE):
        batch = commits[index : index + BATCH_SIZE]
        prompt = build_prompt(batch)
        try:
            result = subprocess.run(
                argv,
                input=prompt,
                text=True,
                capture_output=True,
                cwd=str(repo),
                timeout=600,
            )
        except FileNotFoundError as error:
            raise PickError(f"AI command not found: {argv[0]}") from error
        except subprocess.TimeoutExpired as error:
            raise PickError("AI command timed out") from error
        if result.returncode != 0:
            detail = result.stderr.strip() or result.stdout.strip()
            raise PickError(f"AI command failed ({result.returncode}): {detail[:1000]}")
        decisions.update(parse_decisions(result.stdout, batch))
    return decisions


def apply_picks(repo: Path, shas: list[str]) -> bool:
    for sha in shas:
        if already_picked(repo, sha):
            print(f"skip   {sha[:12]} already picked")
            continue
        result = subprocess.run(
            ["git", "-C", str(repo), "cherry-pick", "-x", sha],
            text=True,
            capture_output=True,
        )
        if result.returncode != 0:
            print(f"pick   {sha[:12]} CONFLICT", file=sys.stderr)
            detail = result.stderr.strip() or result.stdout.strip()
            if detail:
                print(detail, file=sys.stderr)
            print(
                "\nResolve the conflict, run `git cherry-pick --continue`, then rerun "
                "`just pick-upstream`. Applied commits are skipped by their cherry-pick trailer.",
                file=sys.stderr,
            )
            return False
        print(f"pick   {sha[:12]} picked")
    return True


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="fetch and classify only; do not pick or write the ignore/state files",
    )
    args = parser.parse_args()
    try:
        repo = repo_root()
        ensure_upstream_remote(repo)
        if not args.dry_run:
            check_clean(repo)
        print("Fetching upstream ...")
        git(repo, "fetch", "upstream", "--prune")
        target = git(repo, "rev-parse", "upstream/main").stdout.strip()
        ignore_path = repo / IGNORE_FILE
        state_path = repo / STATE_FILE
        start = read_state(state_path)
        if start is None:
            start = git(repo, "merge-base", "HEAD", target).stdout.strip()
            print(f"No state file; starting at merge-base {start[:12]}")
        if git(repo, "rev-parse", "--verify", "--quiet", f"{start}^{{commit}}", check=False).returncode != 0:
            raise PickError(f"state commit {start} does not exist locally")
        if start != target:
            if git(repo, "merge-base", "--is-ancestor", start, target, check=False).returncode != 0:
                raise PickError(
                    f"state commit {start[:12]} is not an ancestor of upstream/main; upstream history changed"
                )
        commits = pending_commits(repo, start, target) if start != target else []
        entries = load_ignore_entries(ignore_path)
        candidates = []
        for commit in commits:
            reason = ignored_reason(commit["sha"], entries)
            if reason is not None:
                print(f"ignore {commit['sha'][:12]} ignored list: {reason}")
                continue
            if already_picked(repo, commit["sha"]):
                print(f"skip   {commit['sha'][:12]} already picked")
                continue
            candidates.append(commit)
        if not candidates:
            print("Nothing new to triage.")
            if not args.dry_run and start != target:
                write_state(state_path, target)
                print(f"State advanced to {target[:12]}.")
            return 0
        print(f"Triaging {len(candidates)} commit(s) with AI ...")
        decisions = classify(repo, candidates)
        picks = [commit["sha"] for commit in candidates if decisions[commit["sha"]]["decision"] == "pick"]
        ignores = [commit for commit in candidates if decisions[commit["sha"]]["decision"] == "ignore"]
        for commit in candidates:
            info = decisions[commit["sha"]]
            print(f"{info['decision']:<6} {commit['sha'][:12]} {commit['subject']}")
            print(f"       {info['reason']}")
        if args.dry_run:
            print("Dry run: no commits picked and no files written.")
            return 0
        if not apply_picks(repo, picks):
            return 1
        for commit in ignores:
            info = decisions[commit["sha"]]
            append_ignore_entry(ignore_path, commit["sha"], info["reason"])
            print(f"recorded ignore {commit['sha'][:12]} in {IGNORE_FILE}")
        write_state(state_path, target)
        print(f"State advanced to {target[:12]}.")
        if picks or ignores:
            print(f"Bookkeeping is in {IGNORE_FILE} and {STATE_FILE}; review and commit it.")
        return 0
    except PickError as error:
        print(f"error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
