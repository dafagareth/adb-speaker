"""Serve a synthetic Linux release archive over localhost and exercise install.sh.
Check SHA-256 verification (including CRLF multi-file checksums), installation,
upgrade, mismatch rejection without clobbering existing files, and uninstall.
"""

# Copyright (c) 2026 dafagareth
# SPDX-License-Identifier: MIT

from functools import partial
import hashlib
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tarfile
import tempfile
import threading
import unittest

ROOT = Path(__file__).resolve().parents[1]
INSTALLER = ROOT / "install.sh"
ARCHIVE = "adb-speaker-linux-x86_64.tar.gz"


class QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self, format, *args):
        pass


def write_release(directory, version="0.3.0", checksum_override=None, broken_binary=False):
    stage = directory / "stage"
    app_dir = stage / "adb-speaker"
    app_dir.mkdir(parents=True, exist_ok=True)
    binary = app_dir / "adb-speaker"
    if broken_binary:
        binary.write_text("#!/bin/sh\nexit 127\n")
    else:
        binary.write_text(f"#!/bin/sh\necho 'adb-speaker {version}'\n")
    binary.chmod(0o755)
    archive = directory / ARCHIVE
    with tarfile.open(archive, "w:gz") as tar:
        tar.add(app_dir, arcname="adb-speaker")
    digest = checksum_override or hashlib.sha256(archive.read_bytes()).hexdigest()
    (directory / "SHA256SUMS").write_bytes(
        f"{digest}  {ARCHIVE}\n{'0' * 64}  adb-speaker-windows-x86_64.zip\r\n".encode("ascii")
    )


@unittest.skipUnless(
    os.name != "nt"
    and platform.system() == "Linux"
    and platform.machine() == "x86_64"
    and (shutil.which("curl") or shutil.which("wget")),
    "requires Linux x86_64 with curl or wget",
)
class InstallScriptTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.serve_dir = self.root / "release"
        self.serve_dir.mkdir()
        self.install_dir = self.root / "share/adb-speaker"
        self.bin_dir = self.root / "bin"
        handler = partial(QuietHandler, directory=str(self.serve_dir))
        self.server = ThreadingHTTPServer(("127.0.0.1", 0), handler)
        self.port = self.server.server_address[1]
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.temp.cleanup()

    def run_installer(self, *args):
        env = {
            **os.environ,
            "ADB_SPEAKER_BASE_URL": f"http://127.0.0.1:{self.port}",
            "ADB_SPEAKER_INSTALL_DIR": str(self.install_dir),
            "ADB_SPEAKER_BIN_DIR": str(self.bin_dir),
        }
        return subprocess.run(
            ["sh", str(INSTALLER), *args],
            env=env,
            capture_output=True,
            text=True,
            timeout=15,
        )

    def test_install_rejects_bad_checksum_and_uninstalls(self):
        write_release(self.serve_dir, version="0.3.0")
        result = self.run_installer()
        self.assertEqual(result.returncode, 0, result.stderr)
        link = self.bin_dir / "adb-speaker"
        self.assertTrue(link.is_symlink())
        self.assertEqual(
            subprocess.check_output([str(link), "--version"], text=True).strip(),
            "adb-speaker 0.3.0",
        )

        # Bad checksum must fail without removing the working installation.
        write_release(self.serve_dir, version="0.4.0", checksum_override="f" * 64)
        bad = self.run_installer()
        self.assertNotEqual(bad.returncode, 0)
        self.assertIn("SHA-256 mismatch", bad.stderr)
        self.assertEqual(
            subprocess.check_output([str(link), "--version"], text=True).strip(),
            "adb-speaker 0.3.0",
        )

        # Broken binary on host must fail without clobbering the working installation.
        write_release(self.serve_dir, version="0.4.0", broken_binary=True)
        broken = self.run_installer()
        self.assertNotEqual(broken.returncode, 0)
        self.assertIn("glibc 2.35+", broken.stderr)
        self.assertEqual(
            subprocess.check_output([str(link), "--version"], text=True).strip(),
            "adb-speaker 0.3.0",
        )

        # Uninstall cleans up both symlink and install directory, and is idempotent.
        for _ in range(2):
            removed = self.run_installer("--uninstall")
            self.assertEqual(removed.returncode, 0, removed.stderr)
            self.assertFalse(link.exists())
            self.assertFalse(self.install_dir.exists())


if __name__ == "__main__":
    unittest.main()
