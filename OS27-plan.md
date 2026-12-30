# Roundtrip UI and UX implementation plan for macOS 27

**Status — Phases 1–7 implemented, live interaction checks pending.** This checklist covers the next design pass. Each phase ends with a behavior someone can verify in the app.

**Goal** — Make it easy to check today’s usage from the menu bar, understand when traffic occurred, and compare networks from a native Mac window. Keep the data readable at every Liquid Glass tint setting.

## Delivery order

| Phase | Deliverable | Depends on | Relative effort |
| --- | --- | --- | --- |
| 1 | Trustworthy values and navigation | Baseline | Small |
| 2 | Native window, toolbar and sidebar | 1 | Large |
| 3 | Shared date selection and interactive charts | 1, 2 | Large |
| 4 | Sortable Networks table and search | 2, 3 date model | Medium |
| 5 | Overview hierarchy and comparisons | 3, 4 | Medium |
| 6 | Popover and selectable menu bar content | 1, 3 | Medium |
| 7 | Interaction feedback and motion | 2–6 | Medium |
| 8 | Settings, keyboard and accessibility review | 2–7 | Medium |
| 9 | App icon, packaging and release checks | 1–8 for release | Medium |

Ship phase 1 independently. Split phase 3 into date navigation and chart work. Start icon exploration alongside phase 2. Keep historical comparisons, live rates and CSV export in separate changes so each can ship once its data checks pass.

## Baseline and constraints

- [ ] Run `swift test`, `swift build` and `swift build -c release`. Record the toolchain and results. The last review had 27 passing tests.
- [ ] Capture Overview, Networks, Detail, Settings and the popover with repeatable data from `PreviewSupport.swift` and a disposable SQLite store. Include empty, sparse, dense, offline, missing SSID, stale and live-only states. Use `DESIGN.md` and these captures to document intentional visual changes.
- [ ] Keep the macOS 13 deployment target in `Package.swift`. Build with the macOS 27 SDK, prefer standard components, and guard newer APIs with availability checks. Test the older path separately.
- [ ] Preserve local SQLite history, existing preferences, menu-bar-only launch, the six period shortcuts, the dedicated Settings controller, network attribution, and the distinct scopes of Reset Today and Clear History.
- [ ] Use day, week and month boundaries from the user’s calendar. Resolve each screen refresh against one timestamp. Use the last good snapshot time for stale values.

Swift filenames below are relative to `Sources/Roundtrip` or `Sources/RoundtripCore`. Regression tests belong in `Tests/RoundtripTests`.

## 1. Make status and navigation reliable

**Files** — `Models/NetworkStatus.swift`, `Stores/AppState.swift`, `Views/MenuBarExtraLabel.swift`, `Views/MenuBarView.swift`, `Views/SettingsView.swift`, `App/MainNavigation.swift`, `App/RoundtripCommands.swift`.

- [x] Derive menu bar text, symbol, help and accessibility value from the same availability state. Show a dash while loading or unavailable, a real zero for a successful empty read, and the last value with a warning when stale. Identify live-only tracking in the tooltip and popover.
- [x] Keep recorded totals visible when offline or missing Wi-Fi permission. On a failed refresh across midnight, label the last snapshot by date or suppress the previous day’s total until the new day loads.
- [x] Expire reset and history-cleared feedback after three seconds, on fresh usage or on dismissal. Cancel pending dismissal tasks when the view closes or another operation starts. Keep failures visible until retry or dismissal.
- [x] Make Show Network Detail preserve its originating sidebar section. Route Back and ⌘[ through the same action. Ensure commands bring forward the correct window when only the menu bar or Settings is open.
- [x] Extend `UsageAvailabilityTests.swift` and `HistoryManagementTests.swift` for stale rollover, unavailable versus zero, recovery, and navigation from both sections.

**Acceptance** — A failed first read never displays 0 B as measured usage. A retry records queued bytes once. Opening Detail through a shortcut from Networks and returning restores search, scroll and row focus.

**Verification** — Swift 6.4 on arm64 macOS 27. The baseline had 27 passing tests. All 30 tests passed after phase 1, including stale rollover, recovered totals and navigation from both sections. Debug and release builds and the bundled launch check passed. The dashboard now uses one window so repeated commands target the same instance.

- [ ] Desktop inspection timed out. Verify menu bar help and warning symbols, transient success messages with disposable data, window activation from Settings, and keyboard focus and scroll restoration after ⌘[.

## 2. Adopt native macOS window structure

**Files** — `App/RoundtripApp.swift`, `Views/ContentView.swift`, `Views/OverviewView.swift`, `Views/DashboardSidebar.swift`, `Views/NetworkDetailView.swift`, `Support/RoundtripPalette.swift`.

- [x] Move window layout into the root view. Use `NavigationSplitView` with a resizable, collapsible sidebar and native selection. Keep Overview and Networks as destinations. Settings opens the existing window without changing the selected section.
- [x] Place Back, title, period controls and search in the system toolbar as appropriate for each screen. Give the title room to truncate with a full-name tooltip. Remove duplicate headers and manual edge dividers as their system equivalents take over.
- [x] Preserve the Networks view’s search, selection and scroll state across detail navigation. If opening multiple windows is supported, keep navigation local to each window and share the usage store.
- [x] Replace hardcoded interface colors with semantic label, separator, selection and background styles. Keep distinct data colors for downloads and uploads and a separate system accent for interactive selection.
- [x] Let macOS 27 supply the uniform toolbar and edge-to-edge sidebar. Use system materials for the popover and menus. Reserve custom glass for an isolated control only when native styling falls short. Keep chart plots, metric text and table cells on standard content surfaces.

**Acceptance** — At 820 × 560 and wider sizes, hiding or resizing the sidebar preserves navigation and readable controls. Repeated Command-Comma and sidebar Settings actions focus one Settings window. Check active and inactive windows, both appearances, clear and tinted glass, Reduce Transparency and Increase Contrast.

**Verification** — All 30 tests, the debug and release builds, and the local bundle launch check passed. A disposable SwiftUI window on macOS 27 rendered Overview, Networks and Detail at 820 × 560 and returned to Networks at 1050 × 640 in dark mode. The toolbar switched between period controls and search. Long network titles truncated while the session count and Last Month stayed visible.

- [ ] Desktop inspection timed out. Verify interactive sidebar resizing and collapse, repeated Settings activation, typed search and scroll/focus restoration, active-window styling and system glass, contrast and transparency preferences on the packaged app.

**Toolbar follow-up** — The earlier packaged executable reported both minimum OS and linked SDK as 13.0. The development preview reported minimum OS 13.0 and SDK 27.0 using SwiftPM’s native builder. The launch script now checks the linked SDK before replacing the application. Overview and Detail use native titles and subtitles. Networks uses toolbar search and one inline glass group for period navigation on macOS 26 and later. Offscreen captures confirmed layout at 820 and 1100 points but could not reproduce live sidebar compositing. Packaged appearance and keyboard checks remain on hold.

## 3. Make time and chart inspection consistent

### 3A. Shared date navigation

**Files** — `UsageSelection.swift`, `UsageAggregator.swift`, `Models/NetworkStatus.swift`, `Stores/AppState.swift`, `Views/RangeSelector.swift`, `App/RoundtripCommands.swift`.

- [x] Introduce a calendar unit and anchor date with an explicit follow-current mode. Map the existing six `UsagePeriod` presets and ⌘1–6 commands into that model. Resolve a half-open interval once for totals, breakdown, chart and detail.
- [x] Use a Day / Week / Month segmented picker with previous and next buttons, a date menu or calendar, and a return-to-current action. Display actual historical dates. Disable future navigation and offer a compact menu when toolbar space runs out.
- [x] Preserve the selected interval when drilling into a network. Keep the parent interval on Back. Follow the calendar rollover only in current mode. Restrict live-only history to available data.
- [x] Test short months, leap day, week start preferences, time-zone changes, midnight and 23/25-hour days. Verify records at the interval end appear only in the next period.

**Acceptance** — Selecting a past week, opening a network and returning shows matching dates and totals at every step. Existing shortcuts resolve to their original periods.

**Verification** — All 35 tests and both builds passed. Five new cases cover preset rollover, leap-year month stepping, local week and time-zone boundaries, daylight-saving days, exclusive interval ends, and historical network drill-down. Disposable SwiftUI previews showed the compact selector in Detail at 820 × 560 and the segmented selector in Overview at 1050 × 640 after Back. Both displayed the same cross-year week.

- [ ] Verify calendar selection, cancellation, return-to-current actions and ⌘1–6 in the packaged app.

### 3B. Chart presentation and interaction

**Files** — `Models/UsagePlot.swift`, `RoundtripCore/Models.swift`, `UsagePlotTests.swift`, `Views/UsageBarChart.swift`, `Views/OverviewView.swift`, `Views/NetworkDetailView.swift`, `Views/MenuBarView.swift`, `UsageAggregator.swift`.

- [x] Prototype Swift Charts in Overview with the same fixtures as the custom renderer. Compare tooltip placement, keyboard access, VoiceOver, stacked totals, refresh performance and macOS 13 support. Keep the compact renderer if it fits the 320 pt popover better. Share the same point and selection rules.
- [x] Keep the full time axis. Mark future slots as pending, exclude them from numeric inspection, and draw a Now marker for current periods. Label elapsed gaps as “No recorded usage” when coverage is unknown. Preserve measured zero values where supported.
- [x] Use a zero baseline, three or four byte reference levels and predictable local-time ticks. Keep the peak label on compact plots. Distinguish repeated local hours on daylight-saving days.
- [x] Add a tracking line, highlighted column and edge-aware readout with interval, total, download and upload. Hover previews a slot, click pins it, and a second click or Escape clears it. Restore the pin after hover ends. Support arrow keys and Return from one plot focus stop.
- [x] Offer Both, Download and Upload through the dashboard legend. Update the scale, readout and accessibility summary together. Preserve period totals above the chart.
- [x] Provide an accessible trend summary, busiest interval and per-point values. Use distinct shapes or patterns with Differentiate Without Color. Evaluate Audio Graph support in the prototype.

**Acceptance** — At 10 AM, a future 4 PM slot cannot report 0 B. The first and last tooltips stay inside the window at both text sizes. Hover, keyboard and pinned selection agree. Changing periods clears invalid selections. Sampling preserves a valid pin.

**Renderer decision** — Overview and Network Detail use Swift Charts with fixed slot widths and byte labels. The popover retains custom total bars. Both share the same time slots, pointer and keyboard handling, readout placement and Audio Graph descriptor. The prototype rendered 20 synthetic Overview snapshots in about 94–99 ms with Swift Charts and 101–108 ms with the previous renderer. This measures offscreen rendering only. The saved history records nonzero deltas, so a missing bucket remains unknown.

**Verification** — All 41 tests and both builds passed. Native macOS 27 previews covered sparse and full days, first and last pins, both text sizes, compact and dashboard widths, and striped uploads. Tests cover selection, filtering, daylight-saving labels, missing and future readings, and Audio Graph descriptor updates.

- [ ] Check live hover and keyboard focus, VoiceOver and Audio Graph playback in the packaged app. Verify the Return shortcut fallback on macOS 13 and profile refreshes during live sampling.

## 4. Build a native Networks table

**Files** — `Models/NetworkTable.swift`, `Views/ContentView.swift`, `Views/NetworkDetailView.swift`, `Views/RangeSelector.swift`, `App/RoundtripCommands.swift`, `NetworkTableTests.swift`, `Views/NetworksListView.swift`, `Models/NetworkStatus.swift`, `Stores/AppState.swift`, `Persistence/UsageStore.swift`.

- [x] Replace fixed-width row stacks with a SwiftUI `Table` using stable network identifiers. Keep headers visible. Support column resizing, optional column visibility and sorting by name, last seen, sessions, download, upload and total.
- [x] Sort raw dates and numbers with a stable tie-breaker. Default to total descending. Persist sort preferences. Keep selection attached to the network as fresh samples change rankings.
- [x] Label the default scope All Time. Reuse phase 3 date ranges for filtered usage. Define session count as sessions overlapping the selected range and label lifetime metadata explicitly. A scoped row opens matching detail. For All Time, provide all-time totals in detail and label its chart interval separately.
- [x] Use toolbar search with ⌘F, a clear button, Escape, result count and Clear Search recovery. Show network type when helpful, a visible Current indicator and full-name tooltips.
- [x] Support arrow-key selection, Return or double-click to open, and a visible detail action for pointer users. Add context actions for opening details, copying a name or summary, and locating the current connection.

**Acceptance** — Test long names, duplicate display names, mixed MB/GB totals, zero matches and 1,000 rows. Sorting is numeric, headers remain accessible and Back restores the same filtered row after a sample arrives.

**Implementation** — The native table defaults to total descending. On macOS 14 and later the header context menu supports column customization. Narrow layouts initially hide Sessions and Last seen. macOS 13 keeps all six columns with horizontal scrolling. Separate SQLite aggregates count overlapping sessions without multiplying usage. The table includes networks with a session but no recorded traffic. All Time detail shows lifetime totals alongside an explicitly labeled hourly chart for today.

**Verification** — All 45 tests and the debug and release builds passed. Four new tests cover all six sort keys in both directions, preference restoration, duplicate names, 1,000 rows, zero matches, session boundaries, lifetime totals and scoped detail after sampling. Native macOS 27 previews showed the compact and wide tables, long names, a current connection and a 1,000-network fixture with large text at 820 × 560.

- [ ] Confirm keyboard focus, pointer actions, header customization and VoiceOver in the packaged app. Check scroll restoration after a selected row changes rank and the macOS 13 fallback.

## 5. Improve Overview and network detail

**Files** — `Views/ContentView.swift`, `Models/NetworkStatus.swift`, `Stores/AppState.swift`, `UsageComparison.swift`, `Persistence/SQLiteDatabase.swift`, `UsageComparisonTests.swift`, `Views/OverviewView.swift`, `Views/DashboardMetric.swift`, `Views/NetworkDetailView.swift`, `Persistence/UsageStore.swift`.

- [x] Give total usage the strongest type size. Align secondary metric baselines, reduce separators and expand the plot as the window grows. Wrap metrics into two rows before labels or values collide.
- [x] Compare current usage with the same elapsed part of the previous period. Compare completed periods in full. Define a policy for shorter months and daylight-saving boundaries. Suppress percentage changes for missing coverage, a zero denominator or a reset that breaks comparability. Use neutral wording for increases and decreases.
- [x] Check whether stored data proves comparable coverage. If it cannot, defer affected comparisons until coverage can be tracked reliably. Avoid guessing tracking start from the earliest retained bucket.
- [x] Show each network’s percentage of the selected total, use 7–8 pt comparison bars and expose disclosure on hover and keyboard focus. Add View All Networks carrying the selected interval.
- [x] Distinguish an empty selected range, no tracking history and unavailable storage. Offer a date with recorded activity when known. Keep lifetime session details visually separate from period metrics.

**Acceptance** — Monthly and partial-day comparisons pass deterministic tests. A zero total produces no invalid percentages. The breakdown reconciles with the total before rounding. A historical empty period offers a useful action.

**Comparison policy** — Current periods compare equal elapsed seconds through the last complete minute. This keeps the two durations equal across daylight-saving transitions. When elapsed time exceeds the prior calendar period, hide the change until the current period ends. Completed periods compare full calendar days, weeks or months even when lengths differ. Totals include the current minute.

**Coverage** — SQLite schema 2 records continuous spans from consecutive samples in one session at most 30 seconds apart. Both ranges must be fully covered and the prior total must be positive. Restarts, network changes, counter resets and longer gaps break continuity. Reset Today invalidates coverage for today. Clear History removes all spans. Existing records remain available without inferring coverage. All Time, stale and live-only views omit percentage changes.

**Verification** — All 53 tests and both builds passed. Eight new tests cover calendar boundaries, comparable minutes, migration, sampling gaps, reset handling, zero denominators, network shares and activity dates. Disposable macOS 27 previews covered light and dark windows, a two-row layout with large text, a historical empty range, highly uneven network shares and lifetime session details.

- [ ] Check row hover, keyboard disclosure, View All Networks and the activity-date shortcut in the packaged app.

## 6. Refine the popover and menu bar modes

**Files** — `Models/MenuBarMode.swift`, `Models/NetworkStatus.swift`, `Views/SettingsView.swift`, `Services/SystemNetworkSampleProvider.swift`, `Views/MenuBarView.swift`, `Views/MenuBarExtraLabel.swift`, `App/RoundtripApp.swift`, `Stores/AppState.swift`, `AccountingEngine.swift`.

- [x] Within the 320 pt popover, prioritize today’s all-network total, then download and upload, then the hourly chart. Retain the active network, session duration and full-name tooltip.
- [x] Keep the counterclockwise reset icon, explanatory tooltip and inline confirmation. Keep Open Roundtrip visible, add direct Settings access and put Quit in an overflow menu with ⌘Q.
- [x] Add a stored display preference for daily total, download rate, upload rate, combined rate or icon only. Default existing installations to the daily total. Include units and an accessible label for every mode.
- [x] Compute bytes per second from accepted counter deltas and actual elapsed time between valid samples. Invalidate the rate on startup, disconnect, network switch, counter reset or sleep gap. Keep the rate independent of historical totals and database retries.

**Acceptance** — Verify 5, 10 and 15 second sampling, changes while running, sleep/wake and reconnect. Rates never spike from a baseline change. The popover remains usable at Large text size with simultaneous connection and storage notices.

**Rate policy** — Use the accepted download and upload deltas divided by actual elapsed seconds. Blank the rate on a baseline change, missing counters, nonpositive elapsed time or a gap over 30 seconds. On wake, read the current network path and establish a fresh baseline. Daily reset and storage retries leave the live measurement alone. The saved display mode is shared by Settings and the More actions menu.

**Verification** — All 58 tests and both builds passed. Tests cover changing sampling intervals, timer jitter, a simulated sleep gap, reconnect, network changes, counter resets, failed writes and retry. Native previews showed all five labels and the 320 pt popover in light and dark appearances, including Large text with simultaneous Wi-Fi and storage notices.

- [ ] Verify switching modes and restoring the preference after relaunch, Settings, inline reset, Quit, VoiceOver and physical sleep/wake on the packaged app.

## 7. Add purposeful motion and control feedback

**Files** — `Support/RoundtripMotion.swift`, `App/MainNavigation.swift`, `Tests/RoundtripTests/MotionTests.swift`, `Views/RangeSelector.swift`, `Views/UsageBarChart.swift`, `Views/DashboardMetric.swift`, `Views/MenuBarView.swift`, `Views/UsageStorageNotice.swift` and navigation views.

Prefer system feedback for native controls. Use the following starting values for custom interactions.

| Trigger | Treatment | Target |
| --- | --- | --- |
| Hover or keyboard focus | Subtle background and visible focus ring | 100–120 ms |
| Custom button press | Scale to 0.96 and release | 100 ms |
| Period selection | Move one custom indicator if needed | 180–200 ms |
| User changes dates | Numeric transition and comparable bar interpolation | 220–250 ms |
| Chart granularity changes | Crossfade between plots | 150 ms |
| Chart inspection | Immediate cursor, fading readout | 100–150 ms |
| Detail and Back | Reverse directional 8–12 pt movement with fade | 180–220 ms |
| Confirmation or warning | Crossfade and adjust height | 180 ms |

- [x] Keep background samples, menu bar digits and first render visually stable. Animate intentional changes only. Cancel interrupted transitions and guard against stale completion callbacks.
- [x] Honor Reduce Motion with immediate updates or short fades. Keep all state changes visible through text, selection or focus. Give every icon-only action a tooltip and accessible name.

**Acceptance** — Rapidly switch periods, filter the table and open or dismiss Detail during sampling. The final state matches the last action with no overlapping labels, delayed tooltips or unexpected focus changes.

**Implementation** — The native segmented picker handles period selection. Date controls trigger a 240 ms numeric and bar transition. Plots crossfade for 150 ms when their units or slot counts differ, including daylight-saving days. The cursor moves immediately and its readout fades over 125 ms. Incoming Detail and Back content moves 10 pt over 200 ms. Confirmation and warning changes use 180 ms. Custom press and hover feedback lasts 100 and 120 ms respectively. Reduce Motion keeps the static highlights and skips custom movement. Background polling, table filtering and menu bar digits have no custom animation trigger.

**Verification** — All 61 tests and both builds passed. Native macOS 27 previews exercised interrupted period changes, simulated reduced motion, Detail and Back, and changing table filters while synthetic samples arrived. The final filtered view retained the query and showed the latest total. Regression tests cover repeated selections, different calendar lengths and interrupted navigation.

- [ ] Check pointer feedback, focus rings, chart inspection and reset timing in the packaged app with system Reduce Motion on and off.

## 8. Finish Settings and accessibility

**Files** — `Views/SettingsView.swift`, `App/SettingsWindowController.swift`, `Views/UsageExportSheet.swift`, `Stores/AppState.swift`, `Persistence/UsageStore.swift`, `Persistence/UsageExport.swift`, `Persistence/SQLiteDatabase.swift`.

- [x] Use an adaptive grouped form with General, Appearance and Data sections. Explain sampling frequency, preview text size, expose menu bar modes and retain immediate preference updates.
- [x] Display the earliest retained usage date, saved network count and database size when available. Explain SSID permission in context. Add Reveal in Finder for available local storage.
- [x] Use a native destructive confirmation for Clear History. Explain the full deletion scope, default to Cancel and keep retry available after failure. Verify clearing does not restore pending samples.
- [x] As a separate enhancement, export a user-selected date range through a save panel. Include interval, network, download bytes and upload bytes. Test quoting, cancellation, write failure and spreadsheet-safe network names.
- [ ] Walk all screens using keyboard and VoiceOver. Check Command-Comma, ⌘0, ⌘1–6, ⌥⌘N, ⌘F, ⌘[, Return and Escape in context. Verify focus returns to the invoking control after dismissing menus, sheets and detail.

**Acceptance** — At the minimum Settings size and Large text, every option is reachable. Reopening Settings brings forward one window with current preferences. VoiceOver announces selection, units, scope and errors without repeating each sample.

**Verification**

- [x] All 66 tests passed, including pending sample deletion, storage details, date boundaries across daylight saving time, CSV escaping, cancellation and write failures. Release build and packaged launch passed.
- [x] A native preview with synthetic data confirmed that Large text fits at 452 × 360, scrolling reaches Clear History, and reopening Settings reuses the same window.
- [ ] Desktop inspection timed out. Check VoiceOver and keyboard focus on the packaged app, including the native save panel, the Cancel default in Clear History and focus restoration after export.

## 9. Package the visual identity and verify release

**Files** — `script/build_and_run.sh`, application icon assets, `README.md`, `UI_TASKS.md` and `TODO.md`.

- [x] Explore opposing arrows in a circular silhouette with blue and teal layers. Prepare the app icon in Icon Composer and a legible monochrome menu bar symbol. Check small sizes and light, dark, clear and tinted appearances.
- [x] Update SwiftPM bundle staging to include the compiled icon resources, compatible fallback and bundle metadata.
- [ ] Inspect the staged app in Finder and Settings and verify menu-bar-only launch.
- [ ] Update project documentation and record which checks passed, failed or remain unverified. Keep screenshots and test fixtures free of real network names.

### Identity review

[Review the icon appearances and menu bar mark](Assets/Identity.png). Previewed the artwork in six Icon Composer renditions and at 16, 32 and 256 pixels in the fallback icon. Menu bar examples use a sample total.

**Release verification is on hold until the user approves the current work.** Bundle staging, live menu bar rendering and the release checklist remain unverified for this change.

### Release checklist

| Area | Required evidence |
| --- | --- |
| Builds | Passing Swift tests, debug and release builds, and `./script/build_and_run.sh --verify` |
| Compatibility | macOS 13 fallback, macOS 26 glass and macOS 27 native toolbar/sidebar |
| Layout | Minimum and expanded windows, collapsed sidebar, both text sizes, 320 pt popover |
| Appearance | Light, dark, custom accent, clear/tinted glass, inactive window, increased contrast and reduced transparency |
| Input | Pointer, keyboard, VoiceOver, Reduce Motion and Differentiate Without Color |
| Data | Empty, zero, sparse, offline, denied SSID, stale, retry, live-only, reset, clear and rollover |
| Performance | Compare before/after sample processing and scrolling with long history. Profile main-thread reads if sampling interrupts interaction. |

Use disposable data for every destructive test. Verify the packaged app directly for hover, focus, window routing and motion. Record unavailable OS versions or assistive-technology checks explicitly before release.

## Design references

- Use Apple’s window and material guidance for phases 2 and 9. [macOS 27 Golden Gate](https://support.apple.com/en-us/127257) · [Modernize your AppKit app](https://developer.apple.com/videos/play/wwdc2026/289/) · [Materials](https://developer.apple.com/design/human-interface-guidelines/materials) · [App icons](https://developer.apple.com/design/human-interface-guidelines/app-icons)
- Use Apple’s interaction guidance for phases 3, 4 and 7. [Charts](https://developer.apple.com/design/human-interface-guidelines/charts) · [Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables) · [Motion](https://developer.apple.com/design/human-interface-guidelines/motion)
- Compare rate labeling and menu bar customization in phase 6. [Activity Monitor](https://support.apple.com/en-ca/guide/activity-monitor/actmntr1006/mac) · [iStat Menus](https://bjango.com/mac/istatmenus/)
