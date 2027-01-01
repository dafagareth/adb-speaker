#!/bin/sh
# Copyright (c) 2026 dafagareth
# SPDX-License-Identifier: MIT

# Extract the portable tarball into a temporary folder and mount it read-only
# in minimal distro containers with networking disabled.
# Run CLI checks with an empty PATH, then run the bundled ADB and parec.
# Remove the temporary folder on exit.

set -eu
package_test_dir=$(mktemp -d)
trap 'rm -rf "$package_test_dir"' EXIT HUP INT TERM
tar -xzf dist/adb-speaker-linux-x86_64.tar.gz -C "$package_test_dir"
# Plain images across distro families catch missing libraries and glibc issues.
for image in ubuntu:22.04 debian:12-slim fedora:41 archlinux:latest opensuse/tumbleweed; do
    echo "Smoke testing $image"
    docker run --rm --network none \
        -v "$package_test_dir/adb-speaker:/app:ro" "$image" /bin/sh -ec '
        test ! -x /usr/bin/python3
        test ! -x /usr/bin/adb
        test ! -x /usr/bin/parec
        PATH=/nonexistent /app/adb-speaker --help >/dev/null
        PATH=/nonexistent /app/adb-speaker --version >/dev/null
        export LD_LIBRARY_PATH=/app/_internal
        /app/_internal/bin/adb version | grep -q "35\.0\.0"
        /app/_internal/bin/adb --help | grep -q "pair HOST"
        /app/_internal/bin/parec --version >/dev/null
    '
done
