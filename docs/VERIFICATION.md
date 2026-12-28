# Verification

Date: 2026-12-27. Host: macOS 27.3 (arm64), OrcaSlicer 2.5.3, Blood 0.0.25.

## Automated

```text
blood check      -> ok: check
blood lint       -> exit 0 (two advice-only notes: 96-byte copyable Xf, one defensive clone)
blood test       -> ok listed=0 picked=21 executed=21 passed=21 failed=0 skipped=0 refused=0
scripts/build-app.sh -> built dist/OrcaBridge.app (814 KiB binary)
```

The tests cover:

- Real MakerWorld project fixture (`tests/fixtures/live_cat.3mf`, 20 parts, two filament
  extruders): converted 3MF has no `project_settings.config`, `filament_settings_1.config`,
  `slice_info.config` or `filament_sequence.json`; geometry and paint-bearing object files are
  byte-identical to the input; plate/part metadata kept; print-only metadata (`locked`,
  `filament_map_mode`, thumbnail references) removed.
- Synthetic unpainted single-mesh 3MF with scale/translation: 134-byte binary STL, one triangle,
  transformed vertices and unit normal verified component by component.
- Mirrored transform: winding reversal verified.
- Painted single mesh: stays a clean 3MF instead of losing paint in STL.
- External object file through one component: composed transforms verified.
- Multi-part project with `<plate>` metadata: parts and plate ids kept, project/plate files
  dropped.
- Support blocker subtype forces the 3MF path.
- Deep-link parsing for `bambustudioopen://`, `bambustudio://open?file=`,
  `bambustudio://open/?file=`, mixed-case schemes and `orcaslicer://`; URL and `name` hint
  byte-exact; direct `https://` URLs accepted for diagnostics.
- Malformed percent escape, HTTP, userinfo, non-default port, unknown host, unknown scheme and
  empty payload all refused with the expected error.
- Filename sanitisation (path traversal, forbidden characters, Unicode, 200-character names).
- Stable request ids derived from path + name hint, not the changing signature.
- Plain STL detection and error copy.

## Real MakerWorld click (end to end)

A logged-in browser profile was used to load a MakerWorld model page and activate the real
**Open in Bambu Studio** button. The page performed its own `GET /api/v1/design-service/instance/1510261/f3mf`
request and emitted a live signed `bambustudioopen://` link. Opening that captured link through
LaunchServices (`/usr/bin/open`) started the installed `OrcaBridge.app`:

```text
received kot_do_chleba.3mf (7ef900d5)
cleaned 3342688 bytes as clean 3MF (multi-part/painted model, print presets removed)
  -> ~/Library/Application Support/OrcaBridge/models/kot_do_chleba-7ef900d5.3mf
opened in OrcaSlicer: ~/Library/Application Support/OrcaBridge/models/kot_do_chleba-7ef900d5.3mf
```

The complete handling took about 0.45 seconds. The app process exited on its own after opening.
A second test with `launchctl setenv ORCA_BRIDGE_DRY_RUN 1` confirmed the installed app's event
path after the final rebuild, and `pgrep` showed no leftover process.

## OrcaSlicer sees identical geometry and no creator presets

`OrcaSlicer --datadir <copy of user data> --info` on the original 3.34 MB MakerWorld project and
on OrcaBridge's cleaned output:

```text
original / cleaned (identical)
size_x = 47.289810  size_y = 78.768661  size_z = 3.000000
number_of_facets = 106528
manifold = yes
number_of_parts  = 20
volume = 6290.731934
```

The original project emitted this warning during the same load; the cleaned output emitted
nothing:

```text
value "enabled" for ensure_vertical_shell_thickness is not valid, using "ensure_all" instead
```

`OrcaSlicer --export-settings -` showed why the original must not be opened directly:

| File | Serialized settings | Embedded printer / process / filament ids |
| --- | ---: | --- |
| original MakerWorld 3MF | 56,215 bytes (782 keys) | `Bambu Lab A1 0.4 nozzle` / `0.20mm Standard @BBL A1` / `Bambu PLA Basic @BBL A1` |
| OrcaBridge output | 27,414 bytes (738 keys) | none |

Re-running the local `convert` command on the fixture produced bytes identical (`cmp`) to the
file written by the background app during the real click.

## STL path

A synthetic 3MF containing one unpainted tetrahedron and a translation was converted through the
installed binary (`convert`). OrcaSlicer `--info` on the 284-byte STL reported:

```text
size_x = 20.000000  size_y = 20.000000  size_z = 20.000000
min_x = 50.000000   min_y = 60.000000   min_z = 0.000000
number_of_facets = 4
manifold = yes
number_of_parts = 1
volume = 1333.333252
```

## Deliberate OrcaSlicer behaviour

With the user's `project_load_behaviour = ask_when_relevant`, opening the cleaned multi-part 3MF
while another model is already on the plate makes OrcaSlicer 2.5.3 show its own **Drop project
file** dialog with **Import geometry only** preselected. That dialog belongs to OrcaSlicer's
"Ask when relevant" load policy. The cleaned archive contains no printer, filament or process
preset, so accepting the default cannot replace the user's presets. Single-mesh profiles are
delivered as STL and bypass that dialog.

## Cross-platform builds and installers

GitHub Actions CI (run `52200271450`) passed `blood check`, `blood lint`, all 21 tests, the binary
build and the real-fixture conversion on all three runners:

| Runner | Result |
| --- | --- |
| macOS arm64 | success |
| Linux x64 (Ubuntu 24.04) | success |
| Windows x64 | success |

A later CI run (`52200797066`) added installer smoke tests:

- **Linux x64 — success:** packed the binary as the release tarball, ran `install.sh` with it,
  verified `~/.local/bin/orca-bridge`, ran it, checked the generated `.desktop` handler contains
  `x-scheme-handler/bambustudio`, and ran `uninstall.sh` (binary gone).
- **Windows x64 — success:** zipped `orca-bridge.exe` with `install.ps1`/`uninstall.ps1`, ran
  `install.ps1` against that archive, verified the installed exe and the
  `HKCU:\Software\Classes\bambustudio\shell\open\command` registry value, ran the installed exe,
  then confirmed `uninstall.ps1` removed the handler.
- **macOS arm64:** the rerun job was not acquired by a hosted runner (GitHub capacity), not a
  test failure. The earlier macOS CI job and the release dry run both succeeded, and the same
  installer smoke test was run locally on this Mac: `ORCA_BRIDGE_LOCAL_ARCHIVE=<zip> sh install.sh`
  installed `~/Applications/OrcaBridge.app`, claimed both schemes, and
  `~/Applications/OrcaBridge.app/Contents/MacOS/orca-bridge version` printed `OrcaBridge 1.0.0`.

Release workflow dry run `52200410040` (on `main`, before any tag) succeeded for all three
package jobs. The downloaded artifacts were inspected:

- `OrcaBridge-macOS-arm64.zip`: `OrcaBridge.app` with `Contents/MacOS/orca-bridge` (889,808 bytes)
  and `Contents/Info.plist`.
- `OrcaBridge-linux-x64.tar.gz`: single `orca-bridge` ELF 64-bit x86-64 executable.
- `OrcaBridge-windows-x64.zip`: `orca-bridge.exe` (759,808 bytes), `install.ps1`, `uninstall.ps1`.

## Published release: v1.0.0

Release workflow run `52202717566` succeeded on macOS arm64, Linux x64 and Windows x64, and the
publish job created
[`v1.0.0`](https://github.com/seanmckenzie428/orca-bridge/releases/tag/v1.0.0) with:

| Asset | Size | SHA-256 |
| --- | ---: | --- |
| `OrcaBridge-macOS-arm64.zip` | 430,560 B | `96b61362d98bae1c008cd79f887bcc62f1e211c19fff0e535c1c151117d48bc8` |
| `OrcaBridge-linux-x64.tar.gz` | 439,254 B | `9ca4f3b430e5d60eae83aa793a1dc773f6a6bc41ce4416050b54fd5d6afe8f7b` |
| `OrcaBridge-windows-x64.zip` | 396,907 B | `ab1400dc26fb52d35d9b1de57958946eadb64d3bfc2dface905db41558a4818e` |

The documented public macOS/Linux install one-liner was run verbatim on this Mac:

```sh
curl -fsSL https://raw.githubusercontent.com/seanmckenzie428/orca-bridge/main/install.sh | sh
```

It downloaded the latest release asset, installed `~/Applications/OrcaBridge.app`, claimed both
schemes, and the installed binary printed `OrcaBridge 1.0.0` with an ad-hoc signature for
`com.orcabridge.app`. A freshly fetched signed MakerWorld deep link was then sent through
LaunchServices to that release build with `ORCA_BRIDGE_DRY_RUN=1`; the log showed receive → clean
(3,342,688 bytes) → dry-run complete in 0.61 s with no leftover process.
