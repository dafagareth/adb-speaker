#!/bin/sh
# Copyright (c) 2026 dafagareth
# SPDX-License-Identifier: MIT

# Install or remove adb-speaker under ~/.local on Linux.
# Uses the zero-dependency portable archive on compatible x86_64 systems and
# automatically falls back to the source archive on ARM64, musl, or older glibc.
# Verifies SHA256SUMS and tests startup before replacing any existing copy.

set -eu

REPO="dafagareth/adb-speaker"
PORTABLE_ARCHIVE="adb-speaker-linux-x86_64.tar.gz"
SOURCE_ARCHIVE="adb-speaker-source.tar.gz"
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

Installs adb-speaker into ~/.local/share/adb-speaker and symlinks
~/.local/bin/adb-speaker. Uses the portable bundle on compatible x86_64 Linux
and falls back to the source release elsewhere (ARM64, musl, older glibc).
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --version)
            [ $# -ge 2 ] || die "--version requires a value (for example v0.3.1)."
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
if [ "$os" != "Linux" ]; then
    die "This installer is for Linux (detected $os). See https://github.com/$REPO#quick-start"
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

fetch_and_verify() {
    archive="$1"
    expected=$(tr -d '\r' < "$tmp/SHA256SUMS" | awk -v f="$archive" '$2 == f { print $1; exit }')
    [ -n "$expected" ] || die "Archive $archive not found in SHA256SUMS."
    printf 'Downloading %s...\n' "$archive"
    download "$BASE_URL/$archive" "$tmp/$archive"
    actual=$(sha256_file "$tmp/$archive")
    [ "$actual" = "$expected" ] || die "SHA-256 mismatch for $archive."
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

download "$BASE_URL/SHA256SUMS" "$tmp/SHA256SUMS"

installed=0
if [ "$arch" = "x86_64" ] && [ -e /lib64/ld-linux-x86-64.so.2 ]; then
    fetch_and_verify "$PORTABLE_ARCHIVE"
    mkdir -p "$tmp/portable"
    tar -xzf "$tmp/$PORTABLE_ARCHIVE" -C "$tmp/portable"
    if [ -x "$tmp/portable/adb-speaker/adb-speaker" ] &&
        version_out=$("$tmp/portable/adb-speaker/adb-speaker" --version 2>/dev/null); then
        rm -rf "$INSTALL_DIR"
        mv "$tmp/portable/adb-speaker" "$INSTALL_DIR"
        ln -sf "$INSTALL_DIR/adb-speaker" "$BIN_DIR/adb-speaker"
        installed=1
    else
        printf 'Portable binary is not compatible with this system; falling back to source install.\n' >&2
    fi
fi

if [ "$installed" -eq 0 ]; then
    if ! command -v python3 >/dev/null 2>&1 ||
        ! python3 -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 10) else 1)'; then
        die "Source fallback requires Python 3.10+, adb, and parec. See https://github.com/$REPO#from-source"
    fi
    fetch_and_verify "$SOURCE_ARCHIVE"
    mkdir -p "$tmp/source"
    tar -xzf "$tmp/$SOURCE_ARCHIVE" -C "$tmp/source"
    [ -f "$tmp/source/adb-speaker/speaker.py" ] || die "Unexpected source archive layout."
    chmod +x "$tmp/source/adb-speaker/speaker.py"
    version_out=$(python3 "$tmp/source/adb-speaker/speaker.py" --version 2>/dev/null) ||
        die "Failed to run adb-speaker from source archive."
    case "$version_out" in
        "speaker.py "*) version_out="adb-speaker ${version_out#speaker.py }" ;;
    esac
    rm -rf "$INSTALL_DIR"
    mv "$tmp/source/adb-speaker" "$INSTALL_DIR"
    ln -sf "$INSTALL_DIR/speaker.py" "$BIN_DIR/adb-speaker"

    missing=""
    command -v adb >/dev/null 2>&1 || missing="adb"
    command -v parec >/dev/null 2>&1 || missing="${missing:+$missing }parec"
    if [ -n "$missing" ]; then
        printf '\nNote: missing system tools (%s). Install them with:\n' "$missing"
        if command -v apt-get >/dev/null 2>&1; then
            printf '  sudo apt install adb pulseaudio-utils\n'
        elif command -v dnf >/dev/null 2>&1; then
            printf '  sudo dnf install android-tools pulseaudio-utils\n'
        elif command -v pacman >/dev/null 2>&1; then
            printf '  sudo pacman -S android-tools libpulse\n'
        elif command -v zypper >/dev/null 2>&1; then
            printf '  sudo zypper install android-tools pulseaudio-utils\n'
        elif command -v apk >/dev/null 2>&1; then
            printf '  sudo apk add android-tools pulseaudio-utils\n'
        else
            printf '  Install adb and parec (PulseAudio or PipeWire-Pulse) with your package manager.\n'
        fi
    fi
fi

printf 'Installed %s to %s\n' "$version_out" "$BIN_DIR/adb-speaker"
case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *)
        printf '\nAdd %s to PATH to run adb-speaker directly:\n' "$BIN_DIR"
        printf '  export PATH="%s:$PATH"\n' "$BIN_DIR"
        ;;
esac
