# Larchcast developer tasks. Run `just` to list them.

set shell := ["bash", "-euo", "pipefail", "-c"]

default: help

# List available tasks
help:
    @just --list

# Verify required tools are installed
deps:
    @command -v xcodegen >/dev/null || { echo "xcodegen missing: brew install xcodegen" >&2; exit 1; }
    @command -v swiftlint >/dev/null || { echo "swiftlint missing: brew install swiftlint" >&2; exit 1; }
    @command -v node >/dev/null || { echo "node missing: brew install node" >&2; exit 1; }
    @command -v python3 >/dev/null || { echo "python3 missing: install Xcode Command Line Tools" >&2; exit 1; }
    @xcode-select -p >/dev/null 2>&1 || { echo "Xcode not selected: sudo xcode-select -s /Applications/Xcode.app/Contents/Developer" >&2; exit 1; }
    @command -v xcodebuild >/dev/null || { echo "xcodebuild missing: install Xcode 27" >&2; exit 1; }
    @xcrun --find swift-format >/dev/null 2>&1 || { echo "swift-format missing from the Xcode toolchain" >&2; exit 1; }
    @echo "✓ required tools available"

# Regenerate Larchcast.xcodeproj from project.yml
project:
    xcodegen generate

# Build the Debug app
build: project
    xcodebuild -project Larchcast.xcodeproj -scheme Larchcast -configuration Debug \
        -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath build/DerivedData build

# Build, stop running instances and open the Debug app
run: build _stop
    open "build/DerivedData/Build/Products/Debug/Larchcast Dev.app"

# Run the full test suite (app tests plus both local packages)
test: project
    xcodebuild -project Larchcast.xcodeproj -scheme Larchcast -configuration Debug \
        -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath build/DerivedData test
    swift test --filter 'CalculatorEngineTests|SyntaxHighlightingTests'

# Run the isolated end-to-end UI tests
e2e: project
    xcodebuild -project Larchcast.xcodeproj -scheme LarchcastEndToEnd -configuration EndToEnd \
        -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath build/DerivedData \
        -parallel-testing-enabled NO test

# Ask running apps to quit normally, then bound the wait before launching Debug.
_stop:
    #!/usr/bin/env bash
    set -euo pipefail
    quit_pids=""
    if pgrep -x "Larchcast" >/dev/null; then
        osascript -e 'tell application "Larchcast" to quit' >/dev/null 2>&1 &
        quit_pids="$quit_pids $!"
    fi
    if pgrep -x "Larchcast Dev" >/dev/null; then
        osascript -e 'tell application "Larchcast Dev" to quit' >/dev/null 2>&1 &
        quit_pids="$quit_pids $!"
    fi
    for _ in {1..150}; do
        if ! pgrep -x "Larchcast Dev" >/dev/null && ! pgrep -x "Larchcast" >/dev/null; then
            break
        fi
        sleep 0.1
    done
    for pid in $quit_pids; do kill "$pid" 2>/dev/null || true; done
    if pgrep -x "Larchcast Dev" >/dev/null || pgrep -x "Larchcast" >/dev/null; then
        echo "Larchcast did not quit within 15 seconds; quit it before running just run." >&2
        exit 1
    fi

# Lint Swift, settings search, localizations and migrations
lint:
    ./Scripts/lint.sh

# Branding, brand assets and governance checks
check:
    ./Scripts/check-branding.sh
    python3 Scripts/check_brand_assets.py
    python3 Scripts/test_pick_upstream.py
    node Scripts/check-governance.js

# Format Swift sources in place
format:
    ./Scripts/format.sh

# Triage new upstream commits with AI and pick useful ones
pick-upstream *args:
    python3 Scripts/pick_upstream.py {{args}}

# Full preflight check
preflight:
    ./Scripts/preflight.sh

# Run the local checks and tests before pushing
ci-local: check lint test
