# Roundtrip

Roundtrip is a native macOS menu bar utility that monitors network data usage and attributes usage to individual WiFi networks.

## Product Goal

Answer one question quickly:

> How much data have I used on this network?

## Core Features

- Detect the current WiFi network
- Track download and upload usage
- Attribute usage to individual networks
- Track daily, weekly, and monthly usage
- Show network usage history
- Show current session usage
- Run quietly in the macOS menu bar
- Persist usage locally
- Support automatic light/dark appearance

## V1 Screens

1. Menu Bar Popover
2. Overview
3. Network Detail
4. Networks
5. Settings
6. Empty states
7. Disconnected state
8. Error state

## Technology

- Swift
- SwiftUI
- Native macOS APIs
- Local SQLite persistence
- No backend
- No account
- No cloud dependency

## Development Principles

- Prefer native macOS APIs and conventions.
- Keep the architecture simple.
- Do not introduce unnecessary dependencies.
- Keep networking, persistence, and UI concerns separated.
- Do not redesign the UI during implementation.
- Pencil is the visual source of truth.
- DESIGN.md contains the design rules and implementation guidance.

## Implementation Order

1. Application shell
2. Menu Bar Popover
3. Overview
4. Network Detail
5. Networks
6. Settings
7. Empty/error states
8. Network monitoring
9. Usage tracking
10. Persistence
11. Aggregation
12. Reliability testing
