#!/bin/bash
# Guards upstream syncs: only an approved, non-extension fix passes; Raycast removal and legacy
# cleanup commits are refused.
set -uo pipefail

ROOT="${LARCHCAST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$ROOT" || exit 1
STATUS=0

fail() {
    echo "✗ $1" >&2
    STATUS=1
}

APPROVED="${UPSTREAM_SYNC_APPROVED:-0}"
if [ "${1:-}" = "--approved" ]; then
    APPROVED=1
    shift
fi
if [ "$APPROVED" != 1 ] && [ "$APPROVED" != true ]; then
    APPROVED=0
fi

if [ "$#" -ne 2 ]; then
    echo "usage: check-upstream-sync.sh [--approved] <base> <head>" >&2
    exit 2
fi
BASE="$(git rev-parse --verify "$1^{commit}" 2>/dev/null)" || {
    echo "✗ unknown base commit: $1" >&2
    exit 1
}
HEAD="$(git rev-parse --verify "$2^{commit}" 2>/dev/null)" || {
    echo "✗ unknown head commit: $2" >&2
    exit 1
}

if [ "$APPROVED" -ne 1 ]; then
    fail "upstream sync is not approved; label the PR upstream-sync or pass --approved after maintainer approval"
fi

MERGE_BASE="$(git merge-base "$BASE" "$HEAD" 2>/dev/null || echo "$BASE")"
COMMITS="$(git rev-list "$MERGE_BASE..$HEAD" 2>/dev/null || true)"
if [ -z "$COMMITS" ]; then
    fail "upstream sync range $MERGE_BASE..$HEAD contains no commits"
fi

while IFS= read -r commit; do
    [ -n "$commit" ] || continue
    subject="$(git show -s --format=%s "$commit")"
    message="$(git show -s --format=%B "$commit")"
    if grep -Eq '(^|[^0-9])(#|/)(2143|2144)([^0-9]|$)' <<< "$message"; then
        fail "refuses upstream Raycast removal commit $commit: $subject"
    fi
    if grep -Eiq 'legacyextension|raycast[- ]remov|delete[sd]? legacy raycast|remove[sd]? legacy raycast' <<< "$message"; then
        fail "refuses legacy Raycast cleanup commit $commit: $subject"
    fi
done <<< "$COMMITS"

CHANGED="$(git diff --name-only "$MERGE_BASE" "$HEAD" 2>/dev/null || true)"
while IFS= read -r path; do
    [ -n "$path" ] || continue
    case "$path" in
        Scripts/raycast-runtime/*|Larchcast/Features/Extensions/*|Larchcast/Resources/RaycastRuntime.generated.js)
            fail "upstream sync touches extension runtime or host path: $path"
            ;;
    esac
    case "${path##*/}" in
        LegacyExtension*|*RaycastRemoval*|*LegacyRaycastCleanup*)
            fail "upstream sync touches a Raycast removal or legacy-cleanup file: $path"
            ;;
    esac
    case "$path" in
        Larchcast/Migrations/*Legacy*|Larchcast/Migrations/*Raycast*|Larchcast/Migrations/*Cleanup*)
            fail "upstream sync adds a Raycast removal or legacy-cleanup migration: $path"
            ;;
    esac
done <<< "$CHANGED"

if [ "$STATUS" -eq 0 ]; then
    count="$(printf '%s\n' "$COMMITS" | grep -c . || true)"
    echo "✓ approved upstream sync is a non-extension fix ($count commit(s))"
fi
exit "$STATUS"
