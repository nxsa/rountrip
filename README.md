# Roundtrip

Roundtrip is a native, local-first macOS menu bar app that monitors network data usage and attributes it to the active Wi-Fi, Ethernet, VPN, or hotspot connection.

It has no account, cloud sync, or analytics service. Usage data is stored locally in SQLite.

## Current status

The SwiftPM foundation, accounting engine, SQLite persistence, calendar-based aggregation, menu bar popover, overview, network detail chart, settings, diagnostics, and deterministic tests are implemented. Roundtrip runs as a menu-bar-only accessory app and does not appear in the Dock.

The accounting and persistence paths are verified by the test suite. All six calendar periods are now exposed in the overview and network-detail selectors, and the native command menu provides keyboard paths for the overview, each period, and network detail. Day boundaries use the system’s autoupdating calendar, and the live network provider stores Wi-Fi usage under the SSID when macOS location permission is available.

## Requirements

- macOS 13 or later
- Swift 6 toolchain

On first launch, allow Roundtrip’s location permission prompt. macOS requires this permission for CoreWLAN to provide the connected Wi-Fi SSID. Without it, Roundtrip safely falls back to an interface-level identity such as “Wi-Fi (SSID unavailable)”.

Roundtrip stores minute-level usage buckets and sessions locally in SQLite with no automatic retention limit. **Clear History** in Settings → Data deletes all saved usage, sessions, and networks. **Reset Today** in the menu bar popover removes only the current local-calendar day’s usage buckets and preserves older periods.

Choose **Settings → Appearance → Menu bar display** or **More actions → Menu bar display** in the popover to show the daily total (default), download rate, upload rate, combined rate, or just the icon. Rates show bytes per second between samples. A dash means Roundtrip is waiting for a valid measurement. The popover always shows today’s usage across all networks when available.

Choose **Large** under Settings → Appearance → Text size to make the dashboard and menu bar popover easier to read.

## Build and test

From the repository root:

```sh
swift test
swift build --build-system native --scratch-path .build/app
```

For Liquid Glass, use Xcode 26 or later. The deployment target stays at macOS 13. The default Swift 6.4 builder on the development Mac recorded SDK 13 in the executable even with the macOS 27 SDK selected. The launch script uses SwiftPM’s native builder and checks the linked SDK before replacing the existing app. This builder is deprecated, so revisit the workaround when updating Swift.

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

Wi-Fi network identifiers are stable SSID keys (`wifi:ssid:<name>`). Ethernet, cellular, VPN, and other interfaces use interface-scoped keys. Historical rows collected before SSID permission was available remain labeled generically because their original network name was not recorded.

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
| 2026-08-12 | Local-midnight rollover regression tests | Complete: 16 tests passed, including Lagos timezone split |
| 2026-08-12 | SSID-based Wi-Fi identity | Complete: live database recorded `Starfleet` as `wifi:ssid:Starfleet` |
| 2026-08-12 | Reset Today and history preservation | Complete: 17 tests passed; current-day buckets clear while prior periods remain |
| 2026-08-12 | Reset Today menu placement | Complete: action and confirmation live in the menu bar popover |
| 2026-08-12 | Reset Today popover interaction | Complete: inline confirmation stays inside the transient menu surface |
| 2026-08-13 | Hourly chart bar tooltip | Complete: non-empty bars show their hour and total; empty slots and any other popover area dismiss the tooltip |
| 2026-08-14 | Dock visibility | Complete: generated app bundle sets `LSUIElement` so Roundtrip remains menu-bar-only |

## Project tracking

See [`TODO.md`](TODO.md) for the acceptance-criteria-led build checklist and remaining delivery work. The product scope and design rationale are documented in [`PROJECT.md`](PROJECT.md) and [`DESIGN.md`](DESIGN.md).
