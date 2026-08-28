# UI Tasks

Track implementation of the Roundtrip screens from the Pencil design.

The Pencil design at `Rountrip.pen` is the visual source of truth. Match it
closely (see `DESIGN.md`) before introducing implementation-specific changes.

## Screens

### Main windows

- [x] **Overview Dashboard** — the primary dashboard with session stats, usage
      chart, and network breakdown. (done)
- [x] **Networks List** — table of saved networks with name, last seen,
      sessions, down/up/total. (done)
- [x] **Network Detail** — per-network page with metrics, week chart, and
      details grid. (done)
- [x] **Network Detail - Today** — same detail view, today's range. (done)
- [x] **Network Detail - Month** — same detail view, monthly range. (done)
- [x] **Settings** — general / tracking / alerts / data preferences with
      toggles and popups. (done)

### Status states

- [x] **State - Empty** — no data yet. (done)
- [x] **State - Disconnected** — not connected. (done)
- [x] **State - Error** — error state. (done)

### Menu bar

- [x] **Menu Bar Popover** — the app's dropdown/popover panel. (done)
- [x] **Menu Bar Extra (Light)** — the menu bar extra widget. (done)

## Notes

- All `(Dark)` variants in the design are out of scope for the light-mode
  pass and are tracked separately.
- The reusable components (`Sidebar`, `Sidebar Item`, `Segment`,
  `Range Selector`, `Toggle`, `Metric`) are building blocks for the screens
  above, not standalone screens.
