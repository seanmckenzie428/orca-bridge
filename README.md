# OrcaBridge

[![CI](https://github.com/seanmckenzie428/orca-bridge/actions/workflows/ci.yml/badge.svg)](https://github.com/seanmckenzie428/orca-bridge/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/seanmckenzie428/orca-bridge)](https://github.com/seanmckenzie428/orca-bridge/releases/latest)

Turn MakerWorld's **Open in Bambu Studio** button into a clean import in **OrcaSlicer**, without
touching your Orca printer, filament or process presets. Written in
[Blood](https://github.com/anomalyco/blood); the executable is ~0.8 MB and runs only when a
slicer link is clicked.

## Install

**macOS (Apple Silicon) and Linux (x86-64)** — copy this one line into Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/seanmckenzie428/orca-bridge/main/install.sh | sh
```

**Windows 10/11 (x64)** — copy this one line into PowerShell:

```powershell
irm https://raw.githubusercontent.com/seanmckenzie428/orca-bridge/main/install.ps1 | iex
```

Or download an archive yourself from the
[latest release](https://github.com/seanmckenzie428/orca-bridge/releases/latest).

| Platform | Release asset | What the installer does |
| --- | --- | --- |
| macOS 15+, Apple Silicon | `OrcaBridge-macOS-arm64.zip` | Copies `OrcaBridge.app` to `~/Applications`, registers both URL schemes with LaunchServices |
| Linux x86-64 | `OrcaBridge-linux-x64.tar.gz` | Installs `~/.local/bin/orca-bridge`, adds a `.desktop` URL handler, runs `xdg-mime default` |
| Windows 10/11 x86-64 | `OrcaBridge-windows-x64.zip` | Installs to `%LOCALAPPDATA%\Programs\OrcaBridge`, registers both URL schemes under `HKCU\Software\Classes` |

No administrator/sudo rights are needed. You need OrcaSlicer already installed. macOS is verified
end-to-end against a live MakerWorld click and OrcaSlicer 2.5.3. Linux and Windows builds,
conversion tests and installer smoke tests are exercised in GitHub Actions; launching a real
OrcaSlicer installation there is not part of CI, so treat those two as newly supported.

Uninstall:

```sh
# macOS / Linux
curl -fsSL https://raw.githubusercontent.com/seanmckenzie428/orca-bridge/main/uninstall.sh | sh
```

```powershell
# Windows
irm https://raw.githubusercontent.com/seanmckenzie428/orca-bridge/main/uninstall.ps1 | iex
```

None of these touch OrcaSlicer or its profiles.

## What happens when you click

1. MakerWorld builds a `bambustudioopen://...` link on macOS, or a
   `bambustudio://open?file=...` link elsewhere, containing a short-lived signed URL for the
   selected print profile. OrcaBridge is the registered system handler for both schemes.
2. OrcaBridge downloads the signed file with `curl` (HTTPS only, MakerWorld hosts only).
3. It removes the print project data:
   - **One unpainted mesh** → a plain binary STL, with transforms applied. OrcaSlicer imports it
     straight away using whatever printer, filament and process you already have selected.
   - **Several parts, painted colours, or several plates** → a 3MF in which every Bambu/Bambu
     Studio/Orca project file is removed (`project_settings.config`, `print_profile.config`,
     `slice_info.config`, embedded printer/filament/process presets, per-plate JSON/G-code and
     print-only metadata in `model_settings.config`). Geometry, paint data, part names,
     transforms, colours/extruders and plate membership stay intact. No creator print settings
     survive to overwrite yours.
4. It opens the cleaned file in OrcaSlicer. A new copy is stored per model under the app's data
   folder.

On macOS the app receives a URL event through LaunchServices. On Linux and Windows the
registered URL protocol starts `orca-bridge` with the URL as an argument; the same binary parses
it, fetches, cleans and launches OrcaSlicer.

### One OrcaSlicer prompt to know about

OrcaSlicer's **Load Behavior** preference is `Ask when relevant` by default. For the cleaned
multi-part/painted 3MF, if OrcaSlicer already has a model open, it shows its own **Drop project
file** dialog. The default choice is **Import geometry only**; press Return/OK. OrcaSlicer then
loads the model with your current presets. The dialog comes from OrcaSlicer, not OrcaBridge, and
the file contains no presets that could replace yours.

Single-mesh profiles become STL and never trigger that dialog. (If you set OrcaSlicer's Load
Behavior to `Load geometry only`, the multi-part files are loaded without the dialog too.)

## Where files go

| | macOS | Linux | Windows |
| --- | --- | --- | --- |
| Executable | `~/Applications/OrcaBridge.app` | `~/.local/bin/orca-bridge` | `%LOCALAPPDATA%\Programs\OrcaBridge\orca-bridge.exe` |
| Cleaned models | `~/Library/Application Support/OrcaBridge/models` | `~/.local/share/orca-bridge/models` (`$XDG_DATA_HOME`) | `%LOCALAPPDATA%\OrcaBridge\models` |
| Log | `~/Library/Logs/OrcaBridge.log` | `~/.local/state/orca-bridge/orca-bridge.log` (`$XDG_STATE_HOME`) | `%LOCALAPPDATA%\OrcaBridge\OrcaBridge.log` |

Set `ORCA_BRIDGE_ORCA_APP` to the full path of OrcaSlicer's executable (the `.app` on macOS) if it
is installed somewhere unusual. Set `ORCA_BRIDGE_DRY_RUN=1` to fetch and clean without launching
OrcaSlicer. Other overrides: `ORCA_BRIDGE_HOME`, `ORCA_BRIDGE_LOG`, `ORCA_BRIDGE_CURL`.

On Linux, OrcaSlicer is looked up as `orca-slicer` on `PATH`, then in `/usr/bin`,
`/usr/local/bin`, `/opt/orca-slicer/bin`, `/opt/OrcaSlicer/bin`, and the system Flatpak export.
Install `zenity` (or `kdialog`) if you want GUI error dialogs; errors are always logged.

Troubleshooting: failures in the background app show a native alert where available and write the
full error to the log. Usual causes are an expired/blocked MakerWorld link, a MakerWorld page/API
change, or OrcaSlicer not being found. On macOS the first click may prompt the browser to allow
the site to open the app; choose OrcaBridge.

Commands (append to the executable path above if you want to run them from a terminal):

```sh
orca-bridge <bambustudio-link>          # what the OS URL handler calls
orca-bridge handle [--dry-run] <link>   # explicit handler; also accepts a MakerWorld https URL
orca-bridge convert input.3mf output.stl
orca-bridge version
```

`convert` is local-only and does not use the network.

## Safety and privacy

- Only `https://` download URLs are accepted, from `makerworld.bblmw.com`,
  `makerworld.bblmw.cn`, `public-cdn.bblmw.com`, `makerworld.com` and `makerworld.com.cn`.
  Redirects must stay on HTTPS. Other hosts, credentials in URLs, non-default ports and malformed
  percent-escapes are refused before anything runs.
- The MakerWorld signature/query string is never written to the log. It is also not persisted in
  the cleaned file name; names use a short hash of the URL path plus the file-name hint.
- Filenames are sanitised to a safe stem, so a model cannot write outside the models folder.
- No login cookie or token is read, stored or sent by OrcaBridge. The browser authenticates the
  MakerWorld click; the resulting signed CDN URL is fetched exactly as the slicer would.
- No analytics, telemetry, update checks, servers or browser extension.

## Build and test

Requirements: Blood 0.0.25, Clang 16+, and for macOS the Xcode Command Line Tools.

```sh
blood pkg fetch
blood check
blood lint
blood test
sh scripts/build-app.sh     # macOS .app in dist/OrcaBridge.app
```

All download, parsing, conversion and launch logic is Blood. Native glue is a small
Objective-C shim on macOS (`macapp.m`: URL events, alert, LaunchServices claim), a small C shim
on Linux (`platform_unix.c`: alert via zenity/kdialog) and Windows (`platform_win.c`: MessageBoxW).

| File | Contents |
| --- | --- |
| `deeplink.blood` | Deep-link parsing, percent decoding, host allowlist, filename hint |
| `model.blood` | ZIP/3MF parsing, STL writer, preset stripping, model-settings filtering |
| `main.blood` | Cross-platform paths, logging, curl fetch, Orca launch, URL handler, CLI |
| `macapp.m`, `platform_unix.c`, `platform_win.c` | Native glue compiled into the Blood binary per OS |
| `Resources/Info.plist` | macOS app bundle metadata and URL-scheme claims |
| `install.sh`, `install.ps1` | One-line release installers for macOS/Linux and Windows |
| `uninstall.sh`, `uninstall.ps1` | Matching uninstallers |
| `.github/workflows/` | CI on macOS/Linux/Windows and tagged release publishing |
| `*_tests.blood` | 21 Blood tests (parsing, security, fixture conversion, STL math, 3MF cleanup) |
| `tests/fixtures/live_cat.3mf` | Real MakerWorld 3MF fixture (public-domain model) |
| `docs/VERIFICATION.md` | Commands and observed results from validation |

`tests/fixtures/live_cat.3mf` is a captured MakerWorld project from the CC0 "Cat bread clip"
model, kept only for testing; it is not used at runtime.

## Release process

Push a `v*` tag. `.github/workflows/release.yml` builds and tests on macOS arm64, Linux x86-64 and
Windows x86-64, packages the platform archives, writes `SHA256SUMS.txt`, and publishes a GitHub
release. The installers download the assets from the latest release.
