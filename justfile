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
    @echo "✓ required tools available"

# Regenerate Larchcast.xcodeproj from project.yml
project:
    xcodegen generate

# Build the Debug app
build: project
    xcodebuild -project Larchcast.xcodeproj -scheme Larchcast -configuration Debug \
        -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath build/DerivedData build

# Build and open the Debug app
run: build
    open "build/DerivedData/Build/Products/Debug/Larchcast Dev.app"

# Run the full test suite
test: project
    xcodebuild -project Larchcast.xcodeproj -scheme Larchcast -configuration Debug \
        -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath build/DerivedData test

# Lint Swift, settings search, localizations and migrations
lint:
    ./Scripts/lint.sh

# Branding, brand assets and governance checks
check:
    ./Scripts/check-branding.sh
    python3 Scripts/check_brand_assets.py
    node Scripts/check-governance.js

# Format Swift sources in place
format:
    ./Scripts/format.sh

# Full preflight check
preflight:
    ./Scripts/preflight.sh

# Run the local checks and tests before pushing
ci-local: check lint test
