# Changelog

## Unreleased

- Auto-wait and auto-reconnect in `adb-speaker stream` when the phone is not yet connected or disconnects mid-stream (use `--no-reconnect` to exit immediately).
- Add monthly Dependabot updates for GitHub Actions workflows.
- Add a PipeWire-Pulse / PulseAudio startup hint when Linux desktop capture stops before producing audio.

## 0.3.1 — 2027-01-01 (Experimental)

Changes since `v0.3.0`.

- Bundled Android Platform-Tools r35.0.0 (`adb`, including `adb pair`) in the Linux
  portable release instead of Debian's `adb` 28.0.2.
- Added `install.sh` one-line installer (with SHA-256 verification and `--uninstall`)
  for Linux x86_64 portable releases and simplified `README.md` around it.
- Detected ADB `no permissions` device states and printed a Linux udev permissions hint.
- Expanded Linux portable smoke tests across Ubuntu 22.04, Debian 12, Fedora 41,
  Arch Linux, and openSUSE Tumbleweed containers.
- Accessed PyInstaller's `sys._MEIPASS` safely via `getattr`.
- Removed the no-op `--capture` CLI option and scratch `list.txt`.

Physical Windows hardware (including manual double-click checks for `stream.bat`)
and physical USB end-to-end latency remain unverified. `--watch` remains Linux-only,
and Windows capture supports mono/stereo at 48 kHz or below.

## 0.3.0 — 2026-12-31 (Experimental)

Changes since `v0.2.0`.

- Added an Android `AudioTrack` presentation delay estimator (`presentation_delay`)
  to Linux `--watch` output, rebuilt the bundled receiver, and added Java and host
  unit tests.
- Fixed the Linux relay to resume sending audio immediately after the second periodic
  clock probe instead of waiting for its reply, reducing receiver input gaps around
  periodic probes (with regression tests and local pipe checks in `docs/performance.md`).
- Added a double-click `stream.bat` streaming launcher to the Windows portable ZIP
  that keeps the console open when startup or playback fails.
- Clarified ADB device selection errors with actionable steps when no device is found,
  a device is unauthorized or offline, or multiple devices are ready.
- Documented experimental wireless ADB setup, `presentation_delay` caveats, and
  planned Windows improvements; simplified source and build file headers.

Physical Windows hardware (including manual double-click checks for `stream.bat`)
and physical USB end-to-end latency remain unverified. `--watch` remains Linux-only,
and Windows capture supports mono/stereo at 48 kHz or below.

## 0.2.0 — 2026-10-17 (Experimental)

Changes since `v0.1.0`.

- Added Windows WASAPI capture with ADB `exec-in`, session locking, and audio conversion.
  Fixed resampling across capture packets and audio discontinuities.
- Added portable Linux and Windows builds with Python, ADB, and capture tools,
  plus dependency notices, checksums, and smoke checks. Windows pins Platform-Tools r35.0.0.
- Added Linux packet timestamps, clock synchronization, a 50 ms relay queue, and stale-audio
  rejection. Fixed startup timeouts, playback startup, buffer allocation, and cleanup.
- Reorganized Python/native sources and tests; added pip installation, module execution,
  `--version`, Makefile, Linux/Windows CI, draft release workflow, and contributor docs.
- Select capture by OS and reject unsupported options. Removed `--capture pipewire`
  and `--priority`; `--watch` remains Linux-only.

A 900-second screen-locked phone session was reported successful. Windows playback
was demonstrated in a Windows 10 VM; the Windows portable package was also tested
in a Windows Server VM, with audio reported to sound comparable to Linux.
Physical Windows hardware and measured end-to-end latency remain unverified.
Windows capture supports mono/stereo at 48 kHz or below. One session per user;
reconnect requires rerunning the command.

## 0.1.0 — Experimental

Initial version tagged at commit `2bb2780`.

- Linux desktop audio over ADB with a bundled temporary Android receiver; no APK or Java
  needed for normal use. Included PulseAudio capture and experimental PipeWire/priority options.
- `stream`, `tone`, device selection, gain, duration limits, and audio statistics,
  with session locking, cleanup, and disconnect diagnostics.
- Host tests, setup instructions, and MIT license.
