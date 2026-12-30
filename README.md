# Console Scout — Serial Console Terminal with Paste Line Delay & OSC Hex Support

<p align="center">
  <img src="assets/icons/app_icon.png" width="128" height="128" alt="Console Scout Icon" />
</p>

Pasting a switch or router configuration block over a **serial console terminal with paste line delay** matters because raw live-keystroke terminals overrun tiny 16–64 byte hardware UART buffers, dropping characters and scrambling commands. **Console Scout** gives network engineers, ProAV technicians, and lighting programmers a reliable **switch rollover cable terminal for Windows**, macOS, and Linux that buffers every command locally, transmits character-by-character and line-by-line at configurable delays, and lets you **send OSC hex commands**, SSH, Telnet, TCP, and UDP from one tool with reusable macros and session logging.

<p align="center">
  <img src="docs/images/console-scout-terminal.png" alt="Console Scout terminal showing ANSI switch output, custom macro groups, buffered command input bar, and transport selector" />
</p>

<p align="center">
  <img src="docs/images/console-scout-paced-paste.gif" alt="5-second demo of Console Scout expanding macro groups, sending paced switch commands, handling --More-- pagination, and toggling Hex + ASCII dump view" />
</p>

📖 **Full Documentation:** Read the illustrated [**User Manual (`USER_MANUAL.pdf`)**](USER_MANUAL.pdf) for step-by-step setup, pacing tuning, hex escape syntax, OSC show-control examples, and export options.

---

## Key Features

- **Line-Buffered Input & Paced Multi-Line Paste:** Edit full commands locally with `↑`/`↓` history before transmitting. Send single commands or multi-line config scripts with configurable **inter-character delay** (`0–100 ms`), **inter-line delay** (`50–2000 ms`), optional **Wait for Prompt** regex matching, live progress banner (`Pause` / `Resume` / `Abort`), and automatic **`--More--` Auto-Pager**.
- **6 Built-In Transports in One Terminal:**
  - **Serial / RS-232 / USB-Serial:** Pure `dart:ffi` backend (Win32 `kernel32.dll` + POSIX `libc`) with auto-discovery and chipset labeling (FTDI, Silicon Labs CP210x, Prolific PL2303, WCH CH340).
  - **SSH:** Interactive shell via `dartssh2` supporting password and PEM key authentication.
  - **Telnet (RFC 854):** Stateful IAC negotiation handling `WILL`/`WONT`/`DO`/`DONT`, `IAC IAC`, and `SB..SE`.
  - **Raw TCP & UDP:** Unframed sockets with outbound **network interface (`sourceAddress`) selection** and Scout Launcher `--adapter-ip`/`--adapter-name` pre-selection.
  - **OSC 1.0 (Open Sound Control):** Zero-dependency encoder/decoder for show-control addresses, `int32`/`float32`/quoted string/bool/null arguments, and `#bundle` packets (defaults to UDP port `8000`).
- **ANSI Transcript & Synchronized Hex + ASCII Dump:** Virtualized 100,000-line monospace transcript with ANSI SGR colors, optional `HH:mm:ss.SSS` timestamps, `[TX]`/`[RX]`/`[SYS]` badges, live search highlighting, and a 1-click toggle to a 16-byte Hex + ASCII dump.
- **Hex Escape Support & Raw Control Pills:** Toggle `\xNN` escapes (e.g., `\x02PON\x03`) or space-separated hex frames (`02 50 4F 4E 03`) for RS-232 projectors and matrices. Always-accessible pills send `Ctrl+C`, `Ctrl+Z`, `ESC`, `Tab`, `Space`, and `Serial Break` immediately even in Buffered Mode.
- **Collapsible Macro Groups & JSON Library:** Built-in groups for **Cisco Switch**, **Netgear M4250**, **Projector RS-232**, and **OSC Show Control** (all starting collapsed). Create custom groups/macros, stage into the buffer or send paced with one click, and import/export JSON.
- **Session Logging & Export:** Copy ANSI-stripped transcripts to clipboard, export `.log`, `.txt`, or `.csv`, or enable live auto-logging to disk.
- **Built-In Demo Console & Spotlight Walkthrough:** Launch a simulated `CoreSwitch-01` + RS-232 projector responder with a 6-step guided tour (auto-clears in-memory demo data on exit).
- **Synchronized Dark & Light Mode:** Live theme sync with **Scout Launcher** via `network_suite_shared`.

---

## Download & Installation

### Option 1: Install via Scout Launcher (Recommended)
[**Scout Launcher**](https://github.com/Tom-McGuire/Net-App-Launcher) is the unified hub for the Network Scout suite. It downloads, updates, and launches Console Scout alongside companion tools with shared Dark/Light theme sync and default network adapter selection:
- ➡️ [**Download Scout Launcher Releases**](https://github.com/Tom-McGuire/Net-App-Launcher/releases)
- 🔗 [**Scout Launcher Repository**](https://github.com/Tom-McGuire/Net-App-Launcher)

### Option 2: Standalone Release Downloads
Grab pre-built desktop archives (including the `console_scout_cli` headless worker) for **Windows (x64)**, **macOS**, and **Linux (x64)**:
- ➡️ [**Download Console Scout Releases**](https://github.com/Tom-McGuire/Console-Scout/releases)

### Dependencies & Platform Notes
- **No external CLI tools required:** Console Scout runs standalone using native OS serial APIs and pure-Dart network/OSC/SSH transports.
- **Hardware USB-Serial Drivers:** For USB-to-RS232 rollover cables on Windows or macOS, ensure the matching VCP driver is installed if your adapter does not enumerate automatically (FTDI, Silicon Labs CP210x, Prolific PL2303, or WCH CH340).
- **Linux Serial Port Permissions (`dialout`):** Standard Linux accounts need `dialout` group membership to open `/dev/ttyUSB*` or `/dev/ttyACM*` devices (Console Scout also shows a one-click **Copy Fix Command** banner on permission denied):
  ```bash
  sudo usermod -aG dialout $USER
  # Log out and log back in for the change to take effect.
  ```
- **Windows SmartScreen / macOS Gatekeeper:** Releases are free and independent projects without commercial code-signing certificates:
  - **Windows:** If SmartScreen appears, click **More info** → **Run anyway**.
  - **macOS:** Right-click `console_scout.app`, select **Open**, and confirm (or run `xattr -c console_scout.app` in Terminal).

---

## Headless CLI Worker (`console_scout_cli`)

Each release bundles `console_scout_cli` (also used by `scout console ...`, `scout mcp`, and E2E automation), emitting standardized `SuiteCliEnvelope` JSON:

```bash
# List discovered serial ports
console_scout_cli --json ports

# Send a paced command over TCP/Telnet/UDP/Serial/SSH with regex expect matching
console_scout_cli --json send --transport tcp --host 127.0.0.1 --port 19023 \
  --cmd "show version" --char-delay-ms 5 --line-delay-ms 100 --expect "Cisco IOS"

# Send an SSH command (password read from env var, never logged)
MY_SSH_PW=... console_scout_cli --json send --transport ssh --host 10.0.0.1 \
  --username admin --password-env MY_SSH_PW --cmd "show ip interface brief"

# Send an OSC 1.0 message and wait for replies
console_scout_cli --json osc send --host 127.0.0.1 --port 8000 \
  --address /eos/key/go_0 --args 1 --wait-reply-ms 1000

# List or execute saved macros
console_scout_cli --json macros list --group "OSC Show Control"
console_scout_cli --json macros run --macro cisco-show-version --transport tcp --host 10.0.0.1 --port 23

# Inspect or shut down a running GUI instance (SuiteControlServer port 44114)
console_scout_cli --json gui status
```

---

## Build & Test Quick Start

Requires Flutter 3.47+ (Dart 3.14+).

```bash
flutter pub get
flutter analyze
flutter test

# Build desktop app
flutter build linux --release    # or windows / macos

# Build headless CLI worker bundle
dart build cli --target=bin/console_scout_cli.dart -o build/cli
```

---

## License

Released under the [MIT License](LICENSE).
