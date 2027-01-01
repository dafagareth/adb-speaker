#!/bin/sh
# Copyright (c) 2026 dafagareth
# SPDX-License-Identifier: MIT

# Install or remove the portable Linux x86_64 adb-speaker release under ~/.local.
# Verifies SHA256SUMS and tests binary startup before replacing any existing copy.

set -eu

REPO="dafagareth/adb-speaker"
ARCHIVE="adb-speaker-linux-x86_64.tar.gz"
INSTALL_DIR="${ADB_SPEAKER_INSTALL_DIR:-$HOME/.local/share/adb-speaker}"
BIN_DIR="${ADB_SPEAKER_BIN_DIR:-$HOME/.local/bin}"
VERSION=""
UNINSTALL=0

die() {
    printf 'Error: %s\n' "$1" >&2
    exit 1
}

usage() {
    cat <<'EOF'
Usage: install.sh [--version vX.Y.Z] [--uninstall] [--help]

Installs the portable Linux x86_64 adb-speaker release into ~/.local/share/adb-speaker
and symlinks ~/.local/bin/adb-speaker.
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --version)
            [ $# -ge 2 ] || die "--version requires a value (for example v0.3.0)."
            VERSION="$2"
            shift 2
            ;;
        --uninstall)
            UNINSTALL=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "Unknown option: $1 (use --help for usage)."
            ;;
    esac
done

case "$INSTALL_DIR" in
    ""|"/"|"."|"..") die "Refusing unsafe install directory: $INSTALL_DIR" ;;
esac
case "$BIN_DIR" in
    ""|"/"|"."|"..") die "Refusing unsafe bin directory: $BIN_DIR" ;;
esac

if [ "$UNINSTALL" -eq 1 ]; then
    rm -f "$BIN_DIR/adb-speaker"
    rm -rf "$INSTALL_DIR"
    printf 'Removed adb-speaker.\n'
    exit 0
fi

os=$(uname -s)
arch=$(uname -m)
if [ "$os" != "Linux" ] || [ "$arch" != "x86_64" ]; then
    die "Portable Linux installer requires Linux x86_64 (detected $os $arch). See https://github.com/$REPO#quick-start"
fi

download() {
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$1" -o "$2"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$2" "$1"
    else
        die "Either curl or wget is required."
    fi
}

sha256_file() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{ print $1 }'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{ print $1 }'
    else
        die "Either sha256sum or shasum is required to verify the download."
    fi
}

if [ -n "${ADB_SPEAKER_BASE_URL:-}" ]; then
    BASE_URL="${ADB_SPEAKER_BASE_URL%/}"
elif [ -n "$VERSION" ]; then
    case "$VERSION" in
        *[!A-Za-z0-9._-]*) die "Invalid version: $VERSION" ;;
        v*) ;;
        *) VERSION="v$VERSION" ;;
    esac
    BASE_URL="https://github.com/$REPO/releases/download/$VERSION"
else
    BASE_URL="https://github.com/$REPO/releases/latest/download"
fi

parent=$(dirname "$INSTALL_DIR")
mkdir -p "$parent" "$BIN_DIR"
tmp=$(mktemp -d "$parent/.adb-speaker-install.XXXXXX")
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

printf 'Downloading %s...\n' "$ARCHIVE"
download "$BASE_URL/$ARCHIVE" "$tmp/$ARCHIVE"
download "$BASE_URL/SHA256SUMS" "$tmp/SHA256SUMS"

expected=$(tr -d '\r' < "$tmp/SHA256SUMS" | awk -v f="$ARCHIVE" '$2 == f { print $1; exit }')
[ -n "$expected" ] || die "Archive $ARCHIVE not found in SHA256SUMS."
actual=$(sha256_file "$tmp/$ARCHIVE")
[ "$actual" = "$expected" ] || die "SHA-256 mismatch for $ARCHIVE."

tar -xzf "$tmp/$ARCHIVE" -C "$tmp"
[ -x "$tmp/adb-speaker/adb-speaker" ] || die "Unexpected archive layout."
version_out=$("$tmp/adb-speaker/adb-speaker" --version 2>/dev/null) || \
    die "Downloaded binary cannot run on this system (requires glibc 2.35+). Install from source instead: https://github.com/$REPO#from-source"

rm -rf "$INSTALL_DIR"
mv "$tmp/adb-speaker" "$INSTALL_DIR"
ln -sf "$INSTALL_DIR/adb-speaker" "$BIN_DIR/adb-speaker"

printf 'Installed %s to %s\n' "$version_out" "$BIN_DIR/adb-speaker"
case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *)
        printf '\nAdd %s to PATH to run adb-speaker directly:\n' "$BIN_DIR"
        printf '  export PATH="%s:$PATH"\n' "$BIN_DIR"
        ;;
esac
