# adb-speaker

My laptop speakers stopped working, so I built this to use my Android phone as a speaker.
It sends desktop audio through ADB, without installing an Android app.
USB is recommended; wireless ADB is experimental.
Version 0.3.0 is experimental on Linux and Windows.

```mermaid
flowchart LR
    Desktop[Desktop audio] --> Capture[Host capture] --> ADB --> Receiver[Temporary Android receiver] --> Speaker[Phone speaker]
```

## Setup

1. Enable **USB debugging** on your phone (under Developer Options).
2. Connect your phone via USB and tap **Allow** on the computer authorization prompt.
3. Verify connection:
   - With system ADB: `adb devices`
   - With portable release: `.\_internal\bin\adb.exe devices` (Windows) or `./_internal/bin/adb devices` (Linux)
   The phone should be listed as `device`.

### Wireless ADB (experimental)

On Android 11+, connect your computer and phone to the same Wi-Fi network.
Enable **Wireless debugging** in Developer Options, select **Pair device with pairing
code**, then run:

```sh
adb pair PHONE_IP:PAIRING_PORT
adb connect PHONE_IP:CONNECTION_PORT
adb devices
```

Enter the pairing code when prompted. Pairing and connection ports may differ;
use the values shown on your phone. For portable Windows releases, replace `adb`
with `.\_internal\bin\adb.exe`. The portable Linux release bundles Debian's `adb`
28.0.2, which does not include `adb pair`; use system `adb` (Platform-Tools 30+)
for wireless pairing on Linux. Once the connection is listed as `device`, stream to it:

```sh
adb-speaker stream --serial PHONE_IP:CONNECTION_PORT
```

For portable releases, use `.\adb-speaker.exe` (Windows) or `./adb-speaker` (Linux).
Wireless streaming has been tested on Linux, with playback gaps and variable delay.
See the [Android wireless ADB guide](https://developer.android.com/tools/adb#connect-to-a-device-over-wi-fi).

## Install and Run

### Portable Releases (Recommended — Zero Dependencies)

Download a package from [Releases](https://github.com/dafagareth/adb-speaker/releases),
then extract the full archive:

- **Windows:** Double-click `stream.bat` if included, or run `.\adb-speaker.exe stream`
  in CMD or PowerShell. The ZIP bundles Python, the WASAPI capture helper, and ADB.
- **Linux (x86_64, glibc 2.35+):** `./adb-speaker stream` (bundles Python, ADB, and `parec`; requires PulseAudio or PipeWire-Pulse; works across distros such as Debian 12+, Ubuntu 22.04+, Fedora, Arch, and openSUSE)

The Windows launcher keeps the window open on errors. Press Ctrl+C to stop playback.

### From Source (pip install — All Linux Distros & Architectures)

For other Linux distros, older glibc (such as Debian 11), musl (Alpine), or ARM64
(such as Raspberry Pi), install from source. Building or running from source does not
bundle external tools. Ensure prerequisites are installed:
- **Linux:** Python 3.10+, `adb`, and `parec` (with PulseAudio or PipeWire-Pulse):
  - **Debian / Ubuntu / Mint:** `sudo apt install python3 adb pulseaudio-utils`
  - **Fedora:** `sudo dnf install python3 android-tools pulseaudio-utils`
  - **Arch / Manjaro / EndeavourOS:** `sudo pacman -S python android-tools libpulse`
  - **openSUSE:** `sudo zypper install python3 android-tools pulseaudio-utils`
  - **Alpine:** `sudo apk add python3 android-tools pulseaudio-utils`
- **Windows:** Python 3.10+, `adb` on PATH, and compiled [WASAPI helper](docs/internals.md#windows-helper) on PATH.

```sh
python -m pip install .
adb-speaker stream
# Or run without installing:
python speaker.py stream
```

## Use

```sh
adb-speaker stream                 # Play desktop audio on the phone
adb-speaker stream --watch         # Show audio statistics (Linux only)
adb-speaker tone                   # Check phone playback
adb-speaker stream --serial SERIAL # Choose one connected phone
adb-speaker --help
```

Adjust the phone's media volume; `--gain 0.5` halves the receiver gain.
Use `--seconds 60` for a timed stream. Ctrl+C stops playback. After a cable
disconnect, reconnect and run again. One session can run per user.

## Troubleshooting

- **Phone missing:** check the USB data cable and enable USB debugging.
  On Linux, you may need Android udev rules. On Windows, if the phone is not listed,
  install your manufacturer's [OEM USB Driver](https://developer.android.com/studio/run/oem-usb)
  (or [Google USB Driver](https://developer.android.com/studio/run/win-usb) for Pixel devices).
- **Phone unauthorized:** unlock it and tap **Allow** on the USB debugging prompt.
- **No USB permissions (Linux):** configure Android udev rules (for example, install `android-sdk-platform-tools-common` on Debian/Ubuntu or `android-udev` on Arch), reload udev, and reconnect the phone.
- **Phone offline:** reconnect it and try again.
- **Multiple phones ready:** run `adb-speaker stream --serial SERIAL` with a serial from the error message.
- **No sound:** check phone volume, then try `tone`. If it works, check desktop
  capture; on Linux, `pactl info` should reach your audio server. Windows output
  must be mono/stereo at 48 kHz or below.
- **Audio gaps or delay:** try another cable or USB port; for wireless, compare with USB.
  On Linux, record a `--watch` log.
  Compare underruns within one session. Packet age is not total playback latency.
- **Session already running:** stop the existing process. An old lock file alone
  does not hold the lock.
- **Cleanup incomplete:** reconnect and run the printed cleanup command while no
  stream is active; it removes temporary receiver files.

See [internals and development](docs/internals.md), [contributing](docs/internals.md#contributing),
and [changelog](CHANGELOG.md). Windows playback has been tested in VMs, including
the portable package in a Windows Server VM. Physical Windows hardware and measured
end-to-end latency remain unverified.

## License

Copyright (c) 2026 dafagareth. [MIT](LICENSE). Bundled dependencies keep their own licenses.
