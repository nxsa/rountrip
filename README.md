# Roundtrip

Roundtrip is a native, local-first macOS menu bar app that monitors network data usage and attributes it to the active Wi-Fi, Ethernet, VPN, or hotspot connection.

It has no account, cloud sync, or analytics service. Usage data is stored locally in SQLite.

## Current status

The SwiftPM foundation, accounting engine, SQLite persistence, calendar-based aggregation, menu bar popover, overview, network detail chart, settings, diagnostics, and deterministic tests are implemented.

The accounting and persistence paths are verified by the test suite. All six calendar periods are now exposed in the overview and network-detail selectors, and the native command menu provides keyboard paths for the overview, each period, and network detail. The live app bundle builds and launches successfully. Direct UI action inspection remains open because this environment does not grant macOS accessibility or screen-capture access to the running app.

## Requirements

- macOS 13 or later
- Swift 6 toolchain

## Build and test

From the repository root:

```sh
swift test
swift build
```

To build the app bundle and launch it:

```sh
./script/build_and_run.sh
```

To launch and verify that the process starts:

```sh
./script/build_and_run.sh --verify
```

The run script stages the SwiftPM executable as `dist/Roundtrip.app` before launching it with macOS `open`.

## Architecture

- `Sources/Roundtrip`: SwiftUI/AppKit macOS application, menu bar UI, settings, monitoring, and app state.
- `Sources/RoundtripCore`: platform-independent accounting, aggregation, formatting, and SQLite persistence.
- `Tests/RoundtripTests`: deterministic accounting, persistence, aggregation, and reliability scenario tests.
- `script/build_and_run.sh`: project-local build and launch entry point.

Network samples are converted into session events by `UsageAccountingEngine`, stored as minute buckets, and summarized through calendar-aware `UsageAggregator` ranges. This keeps aggregation boundaries aligned with the user’s local calendar rather than fixed elapsed durations.

## Verification log

| Date | Check | Result |
| --- | --- | --- |
| 2026-08-11 | Repository bootstrap and initial push | Complete |
| 2026-08-11 | Calendar aggregation tests (`UsageAggregatorTests`) | Complete: 3 focused tests passed |
| 2026-08-11 | Full SwiftPM test suite | Complete: 14 tests passed |
| 2026-08-11 | App bundle build and process launch (`--verify`) | Complete |
| 2026-08-11 | Calendar selector coverage and native command compilation | Complete |
| 2026-08-11 | Live macOS period-selector and shortcut inspection | Blocked: accessibility and screen capture unavailable |
| 2026-08-11 | Wi-Fi smoke check on active `en0` | Complete: active path observed and app relaunched |
| 2026-08-11 | Ethernet device check | Not run: no active Ethernet path |
| 2026-08-11 | VPN device check | Not run: no active VPN route |
| 2026-08-11 | Sleep/wake reliability check | Not run: requires a physical system sleep/wake transition |
| 2026-08-11 | Long-transfer reliability check | Complete: 5 MB over 38 seconds; three minute buckets persisted |

## Project tracking

See [`TODO.md`](TODO.md) for the acceptance-criteria-led build checklist and remaining delivery work. The product scope and design rationale are documented in [`PROJECT.md`](PROJECT.md) and [`DESIGN.md`](DESIGN.md).
