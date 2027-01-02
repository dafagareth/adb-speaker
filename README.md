# adb-speaker

My laptop speakers stopped working, so I built this to use my Android phone as a speaker.
It streams desktop audio over ADB without installing an Android app.
Version 0.3.1 is experimental on Linux and Windows (USB recommended; wireless ADB is experimental).

## Quick start

1. Enable **USB debugging** on your phone (Developer Options), plug it in over USB, and tap **Allow**.
2. Install and run:

- **Linux:**
  ```sh
  curl -fsSL https://raw.githubusercontent.com/dafagareth/adb-speaker/main/install.sh | sh
  adb-speaker stream
  ```
  Installs the zero-dependency portable bundle on x86_64 Linux (glibc 2.35+), and automatically falls back to the source release on ARM64, Alpine/musl, or older glibc (requires Python 3.10+, `adb`, and `parec`). Requires PulseAudio or PipeWire-Pulse. Uninstall with `curl -fsSL https://raw.githubusercontent.com/dafagareth/adb-speaker/main/install.sh | sh -s -- --uninstall`, or grab the tarball manually from [Releases](https://github.com/dafagareth/adb-speaker/releases).

- **Windows:** Download and extract the ZIP from [Releases](https://github.com/dafagareth/adb-speaker/releases), then double-click `stream.bat` (or run `.\adb-speaker.exe stream`). Python, ADB, and the WASAPI capture helper are bundled.

Adjust volume on your phone. Press `Ctrl+C` to stop.

## Usage

```sh
adb-speaker stream                 # Stream desktop audio
adb-speaker stream --watch         # Show live audio stats (Linux only)
adb-speaker tone                   # Play test notes
adb-speaker stream --serial SERIAL # Pick a phone when multiple are connected
```

Other flags: `--gain 0..1` (default `1` for stream, `0.25` for tone), `--seconds N`, `--no-reconnect`, and `--help`. `stream` waits for the phone and reconnects automatically if the cable disconnects.

## Wireless ADB (experimental)

On Android 11+ over the same Wi-Fi, enable **Wireless debugging** → **Pair device with pairing code**, then run `adb pair IP:PAIR_PORT`, `adb connect IP:PORT`, and `adb-speaker stream --serial IP:PORT`.
Portable builds include `adb` at `.\_internal\bin\adb.exe` (Windows) or `~/.local/share/adb-speaker/_internal/bin/adb` (Linux). See the [Android wireless ADB guide](https://developer.android.com/tools/adb#connect-to-a-device-over-wi-fi).

## From source

To run directly from a git checkout (or on Windows without the portable ZIP), install Python 3.10+, `adb`, and `parec` (or the [WASAPI helper](docs/internals.md#windows-helper) on Windows), then run `python -m pip install .` or `python speaker.py stream`.

## Troubleshooting

- **Phone missing / unauthorized / offline:** check the USB data cable, tap **Allow** on the phone, or reconnect. On Windows you may need an [OEM USB Driver](https://developer.android.com/studio/run/oem-usb) (or [Google USB Driver](https://developer.android.com/studio/run/win-usb) for Pixel).
- **No USB permissions (Linux):** install Android udev rules (e.g. `android-sdk-platform-tools-common` on Debian/Ubuntu or `android-udev` on Arch), reload udev, and reconnect.
- **No sound:** check phone volume and try `adb-speaker tone`. On Linux verify `pactl info`; on Windows set output to mono/stereo at 48 kHz or below.
- **Gaps or delay:** try another USB cable/port (or switch from wireless to USB); on Linux inspect `--watch`.
- **Session already running / incomplete cleanup:** stop the existing process, or reconnect and run the printed cleanup command.

See [internals and development](docs/internals.md) and [changelog](CHANGELOG.md). Windows playback has been tested in VMs; physical Windows hardware and end-to-end latency remain unverified.

## License

Copyright (c) 2026 dafagareth. [MIT](LICENSE). Bundled dependencies keep their own licenses.
