# Roundtrip Build Checklist

## Project foundation

- [x] Initialize Git and create the feature branch
- [x] Confirm SwiftPM is the available build path
- [x] Create the SwiftPM macOS application scaffold
- [x] Add the project-local build and run script
- [x] Add the Codex Run action configuration

## Accounting engine

- [x] Define network, connection, session, and usage bucket models
- [x] Implement network monitoring behind a testable protocol
- [x] Implement interface counter sampling behind a testable protocol
- [x] Implement counter delta and reset handling
- [x] Implement session lifecycle and network transition attribution
- [x] Handle disconnect, sleep/wake, and app restart baselines
- [x] Add deterministic unit tests for accounting edge cases

## Local persistence and aggregation

- [x] Add SQLite schema and migration handling
- [x] Add network and session repositories
- [x] Persist usage buckets and recover state after relaunch
- [x] Implement today, yesterday, week, and month aggregation
- [x] Use the autoupdating system calendar for local-day boundaries
- [x] Implement per-network and all-network totals
- [x] Attribute Wi-Fi usage to the SSID when permission is available
- [x] Expose all calendar periods in overview and network detail selectors
- [x] Implement download, upload, and total calculations
- [x] Add persistence and aggregation tests
- [x] Add a confirmation-protected Reset Today action to the menu popover
- [x] Preserve previous periods when resetting today

## Native macOS experience

- [x] Build the menu bar extra and compact usage popover
- [x] Build the overview window
- [x] Build network detail views and historical chart
- [x] Build Settings with launch-at-login and sampling preferences
- [x] Add native commands, keyboard paths, and window behavior
- [x] Run as a menu-bar-only app without a Dock icon
- [x] Support Light/Dark Mode and reduced motion
- [x] Add useful empty, disconnected, and permission-degraded states
- [x] Add click-to-inspect totals to non-empty hourly chart bars

## Reliability and delivery

- [x] Add structured diagnostics for network and accounting events
- [x] Add deterministic reliability scenarios for network switching, sleep/wake, restart, VPN, Ethernet, and long transfers
- [ ] Run the real-device reliability matrix for network switching, sleep/wake, restart, VPN, Ethernet, and long transfers
- [x] Run the active Wi-Fi sampling smoke check
- [x] Run the app restart smoke check
- [x] Run a bounded long-transfer persistence check
- [ ] Run with an active Ethernet path
- [ ] Run with an active VPN route
- [ ] Run a physical sleep/wake transition
- [ ] Verify the complete MVP acceptance checklist
- [x] Run the full test suite and build script
- [x] Add README.md with build, architecture, and verification notes
- [x] Commit the initial implementation
- [ ] Open a pull request for the completed implementation

## Verification notes

- Calendar boundary, chart grouping, persistence, accounting, and reliability tests pass.
- The test suite now has 16 passing tests, including explicit local-midnight rollover coverage.
- The app bundle builds and launches successfully with `./script/build_and_run.sh --verify`.
- The overview and network-detail UI expose today, yesterday, this week, last week, this month, and last month.
- The native `Roundtrip` command menu exposes overview, period, and network-detail actions with keyboard shortcuts.
- Wi-Fi is active on `en0` in the current environment and the app restart smoke check passed.
- The bounded long-transfer check passed: 5 MB over 38 seconds produced three persisted minute buckets on `en0`.
- Live verification recorded the connected SSID as `Starfleet` with the stable key `wifi:ssid:Starfleet`.
- The app bundle now declares the macOS location usage strings required for SSID access. Historical generic `Wi-Fi` rows cannot be renamed retroactively.
- Usage history is stored locally in SQLite without an automatic retention limit; Reset Today deletes only current-day buckets, while Clear History remains the full-history operation.
- Ethernet is inactive, no VPN route is active, and sleep/wake requires a manual device transition.
- Ethernet and VPN real-device checks remain pending until those paths are active.
- Sleep/wake remains pending until a physical system sleep/wake transition can be performed safely.
- Live period-selector and shortcut inspection is still open because macOS accessibility and screen-capture access are unavailable in the current environment.
