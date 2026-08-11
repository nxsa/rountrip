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
- [x] Implement per-network and all-network totals
- [x] Implement download, upload, and total calculations
- [x] Add persistence and aggregation tests

## Native macOS experience

- [x] Build the menu bar extra and compact usage popover
- [x] Build the overview window
- [x] Build network detail views and historical chart
- [x] Build Settings with launch-at-login and sampling preferences
- [ ] Add native commands, keyboard paths, and window behavior
- [x] Support Light/Dark Mode and reduced motion
- [x] Add useful empty, disconnected, and permission-degraded states

## Reliability and delivery

- [x] Add structured diagnostics for network and accounting events
- [x] Add deterministic reliability scenarios for network switching, sleep/wake, restart, VPN, Ethernet, and long transfers
- [ ] Run the real-device reliability matrix for network switching, sleep/wake, restart, VPN, Ethernet, and long transfers
- [ ] Verify the complete MVP acceptance checklist
- [x] Run the full test suite and build script
- [x] Add README.md with build, architecture, and verification notes
- [x] Commit the initial implementation
- [ ] Open a pull request for the completed implementation

## Verification notes

- Calendar boundary, chart grouping, persistence, accounting, and reliability tests pass.
- The app bundle builds and launches successfully with `./script/build_and_run.sh --verify`.
- Live period-selector inspection is still open because macOS accessibility and screen-capture access are unavailable in the current environment.
