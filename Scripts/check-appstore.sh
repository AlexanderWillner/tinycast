#!/bin/bash
# Guards the fork against a Mac App Store target, StoreKit and in-app purchase or payment code.
set -uo pipefail

ROOT="${LARCHCAST_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$ROOT" || exit 1
STATUS=0

fail() {
    echo "✗ $1" >&2
    STATUS=1
}

files() {
    git ls-files --cached --others --exclude-standard -- "$@" 2>/dev/null |
        grep -vE '^Scripts/(check-branding|check-appstore|check-raycast-runtime|check-workflows|check-upstream-sync|preflight)\.sh$|^Scripts/(check-markdown-links\.mjs|check_brand_assets\.py)$' || true
}

scan() {
    local label="$1" pattern="$2"
    shift 2
    local list hits
    list="$(files "$@")"
    [ -n "$list" ] || return 0
    hits="$(printf '%s\n' "$list" | xargs grep -InE "$pattern" 2>/dev/null || true)"
    if [ -n "$hits" ]; then
        fail "$label"
        printf '%s\n' "$hits" | sed 's/^/    /' >&2
    fi
}

scan "StoreKit, in-app purchase or payment code" \
    'StoreKit|SKPayment|SKProduct|SKPaymentQueue|Product\.purchase|AppStore\.sync|Transaction\.updates|restorePurchases|purchase\(' \
    Larchcast Tests Config Scripts project.yml .github Larchcast.xcodeproj
scan "App Store target, export or entitlement configuration" \
    'AppStore|MacAppStore|MAC_APP_STORE|app-store-connect|app-store-com|in-app-payments|com\.apple\.application-identifier|altool|StoreKit\.framework' \
    Larchcast Tests Config Scripts project.yml .github Larchcast.xcodeproj

while IFS= read -r path; do
    [ -n "$path" ] || continue
    case "$path" in
        *.storekit|*.storekit/*) fail "StoreKit configuration file present: $path" ;;
        Config/Profiles/*.provisionprofile) fail "provisioning profile present: $path" ;;
    esac
done < <(files .)

while IFS= read -r entitlement; do
    [ -n "$entitlement" ] || continue
    grep -qiE 'in-app-payments|com\.apple\.application-identifier' "$entitlement" &&
        fail "App Store entitlement present: $entitlement"
done < <(files '*.entitlements')

if [ "$STATUS" -eq 0 ]; then
    echo "✓ Larchcast App Store and payment guard passed"
fi
exit "$STATUS"
