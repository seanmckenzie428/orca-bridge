# OrcaBridge

A background macOS helper that turns MakerWorld's **Open in Bambu Studio** button into a clean
import in **OrcaSlicer**, without touching your Orca printer, filament or process presets.

It is written in [Blood](https://github.com/anomalyco/blood). The installed executable is a
single ~0.8 MB native binary; it runs only when you click a MakerWorld slicer link and exits
immediately afterwards.

## What happens when you click

1. MakerWorld builds a `bambustudioopen://...` link (macOS) containing a short-lived signed URL
   for the selected print profile. OrcaBridge is registered as the system handler for that
   scheme, so the browser starts OrcaBridge instead of Bambu Studio.
2. OrcaBridge downloads the signed file with `/usr/bin/curl` (HTTPS only, MakerWorld hosts only).
3. It removes the print project data:
   - **One unpainted mesh** → a plain binary STL, with transforms applied. OrcaSlicer imports it
     straight away using whatever printer, filament and process you already have selected.
   - **Several parts, painted colours, or several plates** → a 3MF in which every Bambu/Bambu
     Studio/Orca project file is removed (`project_settings.config`, `print_profile.config`,
     `slice_info.config`, embedded printer/filament/process presets, per-plate JSON/G-code and
     print-only metadata in `model_settings.config`). Geometry, paint data, part names,
     transforms, colours/extruders and plate membership stay intact. No creator print settings
     survive to overwrite yours.
4. It opens the cleaned file in `/Applications/OrcaSlicer.app` (or `~/Applications/OrcaSlicer.app`)
   with `/usr/bin/open`. A new copy is stored per model in
   `~/Library/Application Support/OrcaBridge/models/`.

### One OrcaSlicer prompt to know about

OrcaSlicer's **Load Behavior** preference is `Ask when relevant` by default. For the cleaned
multi-part/painted 3MF, if OrcaSlicer already has a model open, it shows its own **Drop project
file** dialog. The default choice is **Import geometry only**; press Return/OK. OrcaSlicer then
loads the model with your current presets. The dialog comes from OrcaSlicer, not OrcaBridge, and
the file contains no presets that could replace yours.

Single-mesh profiles become STL and never trigger that dialog. (If you set OrcaSlicer's Load
Behavior to `Load geometry only`, the multi-part files are loaded without the dialog too.)

## Install

Already installed on this Mac at `~/Applications/OrcaBridge.app`, with both URL schemes routed to
it. To rebuild and reinstall from this folder:

```sh
cd /Users/seanm/.upcomputer/scratch/2026-12-27-i-like-the-variety-of-eddbeb5a/orca-bridge
sh scripts/build-app.sh
sh scripts/install.sh
```

`install.sh` copies the app to `~/Applications/OrcaBridge.app`, registers it with LaunchServices,
and calls `LSSetDefaultHandlerForURLScheme` for `bambustudio://` and `bambustudioopen://`. It does
not need `sudo` and does not change OrcaSlicer's settings.

Uninstall:

```sh
sh scripts/uninstall.sh
```

This removes the app, its cached models and its log. It does not touch OrcaSlicer.

## Use

Click **Open in Bambu Studio** on any MakerWorld model page as usual. If MakerWorld asks you to
confirm the import, click its import button; MakerWorld then emits the deep link, and OrcaBridge
takes over. No browser extension is needed.

The first time you click after installing, the browser may ask whether to allow the site to open
the app; allow it. If a browser insists on choosing an application for `bambustudioopen://`, pick
**OrcaBridge**.

Useful commands:

```sh
~/Applications/OrcaBridge.app/Contents/MacOS/orca-bridge handle --dry-run '<link-or-url>'
~/Applications/OrcaBridge.app/Contents/MacOS/orca-bridge handle '<link-or-url>'
~/Applications/OrcaBridge.app/Contents/MacOS/orca-bridge convert input.3mf output.stl
~/Applications/OrcaBridge.app/Contents/MacOS/orca-bridge claim
~/Applications/OrcaBridge.app/Contents/MacOS/orca-bridge version
```

`--dry-run` fetches, cleans and saves the model but does not launch OrcaSlicer. `convert` is a
local-only utility for inspecting a 3MF; it does not use the network.

## Files and troubleshooting

| Path | Purpose |
| --- | --- |
| `~/Applications/OrcaBridge.app` | Installed app bundle |
| `~/Library/Logs/OrcaBridge.log` | One line per step; errors are logged here |
| `~/Library/Application Support/OrcaBridge/models/` | Cleaned STL/3MF files opened in Orca |
| `~/Library/Application Support/OrcaBridge/tmp/` | In-flight downloads (removed after handling) |

Failures in the background app show a native alert with the reason and point to the log. Usual
causes are an expired/blocked MakerWorld link, a MakerWorld page/API change, or OrcaSlicer not
being in `/Applications` or `~/Applications`.

Optional environment overrides (set them before launching, or for `launchctl setenv` in tests):

| Variable | Meaning |
| --- | --- |
| `ORCA_BRIDGE_ORCA_APP` | Full path to a non-standard OrcaSlicer `.app` |
| `ORCA_BRIDGE_HOME` | Where `models/` and `tmp/` are stored |
| `ORCA_BRIDGE_LOG` | Log file path |
| `ORCA_BRIDGE_DRY_RUN=1` | Fetch and clean, but do not launch OrcaSlicer |

## Safety and privacy

- Only `https://` download URLs are accepted, from `makerworld.bblmw.com`,
  `makerworld.bblmw.cn`, `public-cdn.bblmw.com`, `makerworld.com` and `makerworld.com.cn`.
  Redirects must stay on HTTPS. Other hosts, credentials in URLs, non-default ports and malformed
  percent-escapes are refused before anything runs.
- The MakerWorld signature/query string is never written to the log. It is also not persisted in
  the cleaned file name; names use a short hash of the URL path.
- Filenames are sanitised to a safe stem plus the short hash, so a model cannot write outside
  `models/`.
- No login cookie or token is read, stored or sent by OrcaBridge. The browser already
  authenticates the MakerWorld click; the resulting signed CDN URL is fetched exactly as the
  slicer would.
- No analytics, telemetry, update checks, servers or browser extension.

## Build and test

Requirements: macOS 15+ on Apple Silicon, Blood 0.0.25 (`~/.blood/bin/blood` or on `PATH`), Xcode
Command Line Tools.

```sh
blood check
blood lint
blood test
sh scripts/build-app.sh
```

The package uses Blood's `zip` and `xml` packages, and a ~130-line Objective-C shim
(`macapp.m`) compiled into the Blood binary for `NSApplication` URL events and `NSAlert`; all
download, parsing, conversion and launch logic is Blood.

| File | Contents |
| --- | --- |
| `deeplink.blood` | Deep-link parsing, percent decoding, host allowlist, filename hint |
| `model.blood` | ZIP/3MF parsing, STL writer, preset stripping, model-settings filtering |
| `main.blood` | Paths, logging, curl fetch, Orca launch, app callback, CLI |
| `macapp.m` | macOS URL-event/alert/LaunchServices shim compiled into the binary |
| `Resources/Info.plist` | App bundle metadata and the two URL-scheme claims |
| `*_tests.blood` | 21 Blood tests (parsing, security, real MakerWorld fixture, STL math, 3MF cleanup) |
| `tests/fixtures/live_cat.3mf` | Real MakerWorld 3MF fixture (public-domain model) |
| `docs/VERIFICATION.md` | Commands and observed results from validation |

`tests/fixtures/live_cat.3mf` is a captured MakerWorld project from the CC0 "Cat bread clip"
model, kept only for testing; it is not used at runtime.
