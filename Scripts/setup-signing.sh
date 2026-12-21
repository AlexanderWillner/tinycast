#!/bin/bash
# Creates the stable local self-signed identity once and selects it for Debug builds.
set -euo pipefail

cd "$(dirname "$0")/.." || exit 1
IDENTITY="Larchcast Self-Signed"

if security find-identity -p codesigning | grep -qF "\"$IDENTITY\""; then
    echo "✓ $IDENTITY identity already exists"
else
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
        -keyout "$tmp/key.pem" -out "$tmp/cert.pem" \
        -subj "/CN=$IDENTITY" \
        -addext "basicConstraints=critical,CA:false" \
        -addext "keyUsage=critical,digitalSignature" \
        -addext "extendedKeyUsage=critical,codeSigning" >/dev/null 2>&1
    # macOS security import rejects OpenSSL 3+'s AES-256 PKCS12; legacy keeps 3DES/RC2.
    p12_flag=""
    if openssl version 2>/dev/null | grep -q '^OpenSSL '; then
        p12_flag="-legacy"
    fi
    openssl pkcs12 -export ${p12_flag} -inkey "$tmp/key.pem" -in "$tmp/cert.pem" \
        -name "$IDENTITY" -out "$tmp/identity.p12" -passout pass:larchcast
    security import "$tmp/identity.p12" -k "$HOME/Library/Keychains/login.keychain-db" \
        -P larchcast -A -T /usr/bin/codesign
    echo "✓ created $IDENTITY identity in the login keychain"
fi

if [ -e Config/Local.xcconfig ] && grep -q '^CODE_SIGN_IDENTITY' Config/Local.xcconfig; then
    echo "✓ Config/Local.xcconfig already sets CODE_SIGN_IDENTITY"
else
    mkdir -p Config
    if [ -e Config/Local.xcconfig ]; then
        printf '\nCODE_SIGN_IDENTITY = %s\n' "$IDENTITY" >> Config/Local.xcconfig
    else
        printf 'CODE_SIGN_IDENTITY = %s\n' "$IDENTITY" > Config/Local.xcconfig
    fi
    echo "✓ Config/Local.xcconfig selects $IDENTITY"
fi
