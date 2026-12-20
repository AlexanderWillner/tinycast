#!/bin/bash
# Guards GitHub Actions hygiene: full-SHA pins, no secrets in pull_request workflows, and no PR
# head checkout in pull_request_target workflows, and self-hosted jobs only on trusted events.
set -uo pipefail

ROOT="${LARCHCAST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$ROOT" || exit 1
STATUS=0

fail() {
    echo "✗ $1" >&2
    STATUS=1
}

shopt -s nullglob
workflows=(.github/workflows/*.yml .github/workflows/*.yaml)
if [ ${#workflows[@]} -eq 0 ]; then
    fail "no workflow files found under .github/workflows"
    exit 1
fi

for required in ci.yml dco.yml preflight.yml release.yml; do
    [ -f ".github/workflows/$required" ] || fail "missing required workflow: .github/workflows/$required"
done

for workflow in "${workflows[@]}"; do
    while IFS=: read -r line_no rest; do
        [ -n "$line_no" ] || continue
        value="${rest%%#*}"
        value="$(printf '%s' "$value" | sed -E 's/^[[:space:]]*uses:[[:space:]]*//; s/[[:space:]]+$//')"
        case "$value" in
            ./*) continue ;;
            *@*) ;;
            *)
                fail "$workflow:$line_no action is not pinned to a full commit SHA: $value"
                continue
                ;;
        esac
        ref="${value##*@}"
        if ! [[ "$ref" =~ ^[0-9a-f]{40}$ ]]; then
            fail "$workflow:$line_no action is not pinned to a full 40-character commit SHA: $value"
        fi
    done < <(grep -nE '^[[:space:]]*-?[[:space:]]*uses:' "$workflow" || true)

    if grep -qE '^[[:space:]]*pull_request:' "$workflow"; then
        if grep -nE 'secrets\.|secrets\[' "$workflow" >/dev/null 2>&1; then
            fail "$workflow uses secrets in a pull_request workflow"
        fi
    fi

    if grep -qE '^[[:space:]]*pull_request(_[a-z_]+)?:' "$workflow"; then
        while IFS=$'\t' read -r job runner condition; do
            [ -n "$job" ] || continue
            case "$runner" in
                ubuntu-*|macos-*|windows-*|xcode-*) continue ;;
            esac
            if ! grep -qE "github\.event_name[[:space:]]*==[[:space:]]*['\"]push['\"]" <<< "$condition" ||
                ! grep -qE "github\.event_name[[:space:]]*==[[:space:]]*['\"]workflow_dispatch['\"]" <<< "$condition"; then
                fail "$workflow: job '$job' runs on '$runner' in a pull_request workflow without a trusted push or workflow_dispatch guard"
            elif grep -qE "github\.event_name[[:space:]]*==[[:space:]]*['\"]pull_request(_[a-z_]+)?['\"]" <<< "$condition"; then
                fail "$workflow: job '$job' runs on '$runner' in a pull_request workflow with a condition that allows pull_request events"
            fi
        done < <(awk '
function emit() {
    if (job != "" && runs != "") printf "%s\t%s\t%s\n", job, runs, cond
}
/^jobs:[[:space:]]*$/ { in_jobs = 1; next }
in_jobs && /^[^[:space:]]/ { emit(); in_jobs = 0; job = ""; next }
in_jobs && /^  [A-Za-z0-9_.-]+:[[:space:]]*$/ {
    emit()
    job = $1
    sub(/:$/, "", job)
    runs = ""
    cond = ""
    next
}
in_jobs && job != "" && /^    runs-on:/ {
    runs = $0
    sub(/^[[:space:]]*runs-on:[[:space:]]*/, "", runs)
    sub(/[[:space:]]+#.*$/, "", runs)
    next
}
in_jobs && job != "" && /^    if:/ {
    cond = $0
    sub(/^[[:space:]]*if:[[:space:]]*/, "", cond)
    next
}
END { emit() }
        ' "$workflow")
    fi

    if grep -qE '^[[:space:]]*pull_request_target:' "$workflow"; then
        if grep -nE 'actions/checkout@|git[[:space:]]+checkout|checkout@' "$workflow" >/dev/null 2>&1; then
            fail "$workflow checks out code in a pull_request_target workflow"
        fi
    fi
done

if [ "$STATUS" -eq 0 ]; then
    echo "✓ Larchcast workflow guard passed"
fi
exit "$STATUS"
