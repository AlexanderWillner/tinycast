#!/bin/bash
# Copyright (C) 2026 Alexander Willner and contributors. AGPL-3.0-or-later.
# Fork preflight: attribution, docs links, year, privacy, icon assets, release notes, brand assets
# and static site basics. Never changes files.
set -uo pipefail

ROOT="${LARCHCAST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$ROOT" || exit 1
STATUS=0
YEAR="$(date -u +%Y)"

fail() {
    echo "✗ $1" >&2
    STATUS=1
}

for script in Scripts/check-branding.sh Scripts/gen-brand-assets.sh Scripts/preflight.sh; do
    bash -n "$script" || fail "shell syntax error: $script"
done

# Attribution files and bundled AGPL notices.
for file in LICENSE NOTICE.md MODIFICATIONS.md README.md CONTRIBUTING.md CODE_OF_CONDUCT.md SECURITY.md AGENTS.md; do
    [ -s "$file" ] || fail "missing required documentation or attribution file: $file"
done
grep -q 'GNU AFFERO GENERAL PUBLIC LICENSE' LICENSE ||
    fail "LICENSE is not the GNU Affero General Public License"
grep -q 'Based on Tinycast' LICENSE ||
    fail "LICENSE lost the upstream Tinycast attribution"
grep -q 'Tinycast' NOTICE.md || fail "NOTICE.md lost the upstream Tinycast attribution"
grep -q 'Tinycast' MODIFICATIONS.md || fail "MODIFICATIONS.md lost the upstream Tinycast attribution"
grep -q "Copyright (C) $YEAR" LICENSE ||
    fail "LICENSE copyright year is not the current year ($YEAR)"
for bundled in LICENSE NOTICE.md MODIFICATIONS.md; do
    grep -q "path: $bundled" project.yml || fail "project.yml does not bundle $bundled"
done

# Relative Markdown links across docs, root files and templates.
if command -v node >/dev/null 2>&1; then
    node Scripts/check-markdown-links.mjs || STATUS=1
else
    fail "node is required for Markdown link checks"
fi

# Privacy: required usage descriptions, no analytics or telemetry destinations in the app.
for key in NSAppleEventsUsageDescription NSCameraUsageDescription NSMicrophoneUsageDescription \
    NSCalendarsFullAccessUsageDescription NSRemindersFullAccessUsageDescription; do
    grep -q "<key>$key</key>" Larchcast/Info.plist ||
        fail "Info.plist is missing privacy usage description: $key"
done
telemetry_hits="$(grep -rInE \
    'google-analytics|googletagmanager|mixpanel|sentry\.io|posthog|plausible\.io|segment\.io|amplitude\.com' \
    Larchcast 2>/dev/null || true)"
if [ -n "$telemetry_hits" ]; then
    fail "telemetry or analytics destination present in app sources"
    printf '%s\n' "$telemetry_hits" | sed 's/^/    /' >&2
fi
upstream_domain_hits="$(grep -rInE 'tinycast\.dev' README.md CONTRIBUTING.md SECURITY.md AGENTS.md docs \
    2>/dev/null || true)"
if [ -n "$upstream_domain_hits" ]; then
    fail "upstream Tinycast domain still referenced in docs"
    printf '%s\n' "$upstream_domain_hits" | sed 's/^/    /' >&2
fi

# Icon assets: manifest parses, referenced artwork exists, menu-bar mark and app icon setting exist.
[ -s Larchcast/larchcast.icon/icon.json ] || fail "missing app icon manifest: Larchcast/larchcast.icon/icon.json"
if command -v node >/dev/null 2>&1 && [ -s Larchcast/larchcast.icon/icon.json ]; then
    node -e '
const fs = require("fs"), path = require("path");
const file = process.argv[1], assets = path.join(path.dirname(file), "Assets");
const json = JSON.parse(fs.readFileSync(file, "utf8"));
const names = [];
(function walk(value) {
  if (typeof value === "string" && /\.(svg|png|jpg|jpeg|webp)$/i.test(value)) names.push(value);
  else if (value && typeof value === "object") Object.values(value).forEach(walk);
})(json);
if (names.length === 0) throw new Error("no image layers in icon.json");
for (const name of names) {
  if (!fs.existsSync(path.join(assets, name))) throw new Error("missing icon asset " + name);
}
' Larchcast/larchcast.icon/icon.json || fail "app icon manifest is invalid or references missing artwork"
fi
[ -s Larchcast/Assets.xcassets/MenuBarIcon.imageset/Contents.json ] ||
    fail "missing menu-bar icon set Contents.json"
menu_bar_images="$(find Larchcast/Assets.xcassets/MenuBarIcon.imageset -maxdepth 1 -type f \
    \( -name '*.svg' -o -name '*.png' -o -name '*.pdf' \) 2>/dev/null || true)"
[ -n "$menu_bar_images" ] || fail "menu-bar icon set has no image file"
grep -q 'ASSETCATALOG_COMPILER_APPICON_NAME: larchcast' project.yml ||
    fail "project.yml no longer sets the larchcast app icon"

# Brand assets and the built bilingual website.
./Scripts/check-branding.sh || STATUS=1
python3 Scripts/check_brand_assets.py || fail "brand asset check failed"
python3 website/scripts/check_site.py || fail "website check failed"
if command -v node >/dev/null 2>&1; then
    node --check website/assets/theme-init.js || fail "website/assets/theme-init.js has a syntax error"
    node --check website/assets/site.js || fail "website/assets/site.js has a syntax error"
fi

# Release notes and release workflow wiring.
for file in Scripts/release-notes.sh Scripts/package-release.sh .github/workflows/release.yml; do
    [ -s "$file" ] || fail "missing release file: $file"
done
[ -x Scripts/release-notes.sh ] || fail "Scripts/release-notes.sh is not executable"
bash -n Scripts/release-notes.sh || fail "Scripts/release-notes.sh has a shell syntax error"
grep -q 'larchcast:install' Scripts/release-notes.sh ||
    fail "Scripts/release-notes.sh lost its install marker"
grep -q 'Scripts/release-notes.sh' .github/workflows/release.yml ||
    fail "release.yml no longer composes release notes with Scripts/release-notes.sh"
for script in Scripts/check-migrations.sh Scripts/check-raycast-runtime.sh Scripts/check-branding.sh \
    Scripts/check-appstore.sh Scripts/preflight.sh; do
    grep -q "$script" .github/workflows/release.yml ||
        fail "release.yml no longer runs $script"
done

# Website checks start once the brand site adds built HTML.
website_html="$(find website -type f -name '*.html' 2>/dev/null | head -1 || true)"
if [ -n "$website_html" ]; then
    privacy_pages="$(find website -type f \( -path '*/privacy/*' -o -path '*/datenschutz/*' \) -name '*.html' 2>/dev/null || true)"
    [ -n "$privacy_pages" ] || fail "website has HTML but no privacy page"
    grep -rq "$YEAR" website --include='*.html' ||
        fail "website HTML does not show the current year ($YEAR)"
    site_hits="$(grep -rInE \
        'fonts\.googleapis\.com|fonts\.gstatic\.com|cdn\.jsdelivr\.net|unpkg\.com|cdnjs\.cloudflare\.com|google-analytics|googletagmanager|plausible\.io|posthog|document\.cookie' \
        website --include='*.html' --include='*.css' --include='*.js' 2>/dev/null || true)"
    if [ -n "$site_hits" ]; then
        fail "website uses an external CDN, analytics or cookies"
        printf '%s\n' "$site_hits" | sed 's/^/    /' >&2
    fi
else
    echo "· website/ has no built HTML yet; skipping site checks"
fi

if [ "$STATUS" -eq 0 ]; then
    echo "✓ Larchcast preflight passed"
fi
exit "$STATUS"
