"""Pass command-line arguments to the CLI while mocking tool lookup and playback.
Check defaults, invalid values, and platform restrictions before inspecting the
session call. Test that help works without ADB and bundled helpers come first on PATH.
"""

# Copyright (c) 2026 dafagareth
# SPDX-License-Identifier: MIT

import contextlib
import io
import os
from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import patch

from adb_speaker import cli as speaker

HERE = Path(__file__).resolve().parents[1]


class Tests(unittest.TestCase):
    def test_help_and_empty_command_work_without_adb(self):
        for arguments in ([], ["--help"]):
            with self.subTest(arguments=arguments):
                result = subprocess.run(
                    [sys.executable, str(HERE / "speaker.py"), *arguments],
                    env={**os.environ, "PATH": ""},
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(result.returncode, 0)
                self.assertEqual(result.stderr, "")
                self.assertIn("stream", result.stdout)
                self.assertIn("tone", result.stdout)
                self.assertNotIn("--capture", result.stdout)
                self.assertIn("python3 speaker.py stream", result.stdout)

    def test_version_short_and_long_flags(self):
        for flag in ("-v", "--version"):
            with self.subTest(flag=flag):
                result = subprocess.run(
                    [sys.executable, str(HERE / "speaker.py"), flag],
                    env={**os.environ, "PATH": ""},
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(result.returncode, 0)
                self.assertEqual(result.stdout.strip(), "speaker.py " + speaker.__version__)

    def test_subcommand_help_shows_only_relevant_options(self):
        stream_help = subprocess.run(
            [sys.executable, str(HERE / "speaker.py"), "stream", "--help"],
            env={**os.environ, "PATH": ""},
            capture_output=True,
            text=True,
        )
        self.assertEqual(stream_help.returncode, 0)
        self.assertIn("--seconds", stream_help.stdout)
        self.assertIn("--watch", stream_help.stdout)
        self.assertIn("--no-reconnect", stream_help.stdout)
        self.assertIn("--serial", stream_help.stdout)
        self.assertIn("--gain", stream_help.stdout)

        tone_help = subprocess.run(
            [sys.executable, str(HERE / "speaker.py"), "tone", "--help"],
            env={**os.environ, "PATH": ""},
            capture_output=True,
            text=True,
        )
        self.assertEqual(tone_help.returncode, 0)
        self.assertIn("--serial", tone_help.stdout)
        self.assertIn("--gain", tone_help.stdout)
        self.assertNotIn("--seconds", tone_help.stdout)
        self.assertNotIn("--watch", tone_help.stdout)
        self.assertNotIn("--no-reconnect", tone_help.stdout)

    def test_cli_gain_defaults_and_overrides(self):
        for arguments, expected_gain in [
            (["stream"], 1.0),
            (["stream", "--gain", "0.5"], 0.5),
        ]:
            with (
                self.subTest(arguments=arguments),
                patch.object(sys, "argv", ["speaker.py", *arguments]),
                patch.object(speaker.shutil, "which", return_value="/fake/tool"),
                patch.object(speaker, "stream_with_reconnect") as stream_reconnect,
            ):
                speaker.main()
                stream_reconnect.assert_called_once_with(None, None, expected_gain, False)
        for arguments, expected_gain in [
            (["tone"], 0.25),
            (["tone", "--gain", "1"], 1.0),
            (["stream", "--no-reconnect"], 1.0),
        ]:
            with (
                self.subTest(arguments=arguments),
                patch.object(sys, "argv", ["speaker.py", *arguments]),
                patch.object(speaker.shutil, "which", return_value="/fake/tool"),
                patch.object(speaker, "choose_device", return_value=["adb", "-s", "test-phone"]),
                patch.object(speaker, "receive") as receive,
            ):
                speaker.main()
                receive.assert_called_once_with(
                    ["adb", "-s", "test-phone"],
                    arguments[0],
                    None,
                    expected_gain,
                    False,
                )

    def test_windows_stream_checks_wasapi_helper(self):
        with (
            patch.object(speaker, "IS_WINDOWS", True),
            patch.object(sys, "argv", ["adb-speaker", "stream"]),
            patch.object(speaker.shutil, "which", return_value="/fake/adb"),
            patch.object(
                speaker, "capture_command", return_value=["wasapi_capture.exe"]
            ) as capture,
            patch.object(speaker, "stream_with_reconnect") as stream_reconnect,
        ):
            speaker.main()
            capture.assert_called_once_with()
            stream_reconnect.assert_called_once_with(None, None, 1.0, False)

    def test_no_reconnect_is_rejected_for_tone(self):
        result = subprocess.run(
            [sys.executable, str(HERE / "speaker.py"), "tone", "--no-reconnect"],
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, 2)
        self.assertIn("unrecognized arguments: --no-reconnect", result.stderr)

    def test_watch_is_rejected_for_tone(self):
        result = subprocess.run(
            [sys.executable, str(HERE / "speaker.py"), "tone", "--watch"],
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, 2)
        self.assertIn("unrecognized arguments: --watch", result.stderr)

    def test_watch_is_rejected_on_windows(self):
        with (
            patch.object(speaker, "IS_WINDOWS", True),
            patch.object(sys, "argv", ["adb-speaker", "stream", "--watch"]),
            contextlib.redirect_stderr(io.StringIO()) as stderr,
        ):
            with self.assertRaises(SystemExit):
                speaker.main()
            self.assertIn("--watch is not supported on Windows", stderr.getvalue())

    def test_invalid_numeric_arguments_fail_before_connecting(self):
        for option, value in [
            ("--gain", "nan"),
            ("--gain", "2"),
            ("--seconds", "0"),
            ("--seconds", "inf"),
        ]:
            with (
                self.subTest(option=option, value=value),
                patch.object(sys, "argv", ["speaker.py", "stream", option, value]),
                patch.object(speaker, "receive") as receive,
                contextlib.redirect_stderr(io.StringIO()),
            ):
                with self.assertRaises(SystemExit) as error:
                    speaker.main()
                self.assertEqual(error.exception.code, 2)
                receive.assert_not_called()

    def test_windows_tone_uses_no_capture(self):
        with (
            patch.object(speaker, "IS_WINDOWS", True),
            patch.object(sys, "argv", ["adb-speaker", "tone"]),
            patch.object(speaker.shutil, "which", return_value="/fake/adb"),
            patch.object(speaker, "choose_device", return_value=["adb"]),
            patch.object(speaker, "capture_command") as capture,
            patch.object(speaker, "receive") as receive,
        ):
            speaker.main()
            capture.assert_not_called()
            self.assertEqual(receive.call_args.args[1], "tone")

    def test_frozen_helpers_precede_system_path(self):
        with (
            patch.object(sys, "frozen", True, create=True),
            patch.object(sys, "_MEIPASS", "/bundle", create=True),
            patch.dict(os.environ, {"PATH": "existing"}),
        ):
            speaker.prepare_path()
            self.assertEqual(os.environ["PATH"], str(Path("/bundle/bin")) + os.pathsep + "existing")
