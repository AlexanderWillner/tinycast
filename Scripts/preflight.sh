#!/bin/bash
# Copyright (C) 2026 Alexander Willner and contributors. AGPL-3.0-or-later.
# Fork preflight for the non-store Larchcast repository: branding, notices,
# brand assets and copyright year. Never changes files.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

for script in Scripts/check-branding.sh Scripts/gen-brand-assets.sh Scripts/preflight.sh; do
    bash -n "$script" || {
        echo "✗ shell syntax error: $script" >&2
        exit 1
    }
done

./Scripts/check-branding.sh
python3 Scripts/check_brand_assets.py

echo "✓ Larchcast preflight passed"
