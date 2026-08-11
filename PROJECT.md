## 1. Product Overview

Roundtrip is a lightweight macOS menu bar application that monitors network data usage and attributes that usage to individual WiFi networks.

Users can see:

- Current network
- Current session usage
- Daily usage
- Weekly usage
- Monthly usage
- Historical usage by WiFi network
- Combined usage across all monitored networks
- Upload vs download usage

### Core use case

A user has multiple internet connections:

- WiFi A
- WiFi B
- Mobile hotspot
- Office WiFi

They want to know exactly how much data their Mac consumes on each connection.

Roundtrip automatically detects network changes and attributes network traffic to the network active at that time.

---

# 2. Product Principles

### 1. Invisible by default

Roundtrip should quietly run in the menu bar without demanding attention.

### 2. Instant information

The user should be able to open Roundtrip and understand their current usage within seconds.

### 3. Local-first

Network usage data is personal and doesn't need a server.

**No account. No cloud. No analytics.**

### 4. Accurate enough to trust

Roundtrip should prioritize reliable accounting over flashy functionality.

### 5. Native

It should feel like a Mac utility, not a web application inside a Mac window.

---

# 3. MVP Scope

## Included

### Network detection

Detect:

- Current WiFi SSID
- Network connection/disconnection
- Network transitions
- Network interface
- Connection state

### Usage tracking

Track:

- Downloaded bytes
- Uploaded bytes
- Total bytes

### Time periods

Provide:

- Current session
- Today
- Yesterday
- This week
- Last week
- This month
- Last month
- Custom date range eventually

### Network breakdown

Example:

```
WiFi A
Today       2.4 GB
This week   14.8 GB
This month  51.2 GB

WiFi B
Today       820 MB
This week   4.2 GB
This month  12.6 GB
```

### Global totals

```
All Networks

Today       3.2 GB
This week   19.0 GB
This month  63.8 GB
```

### Upload/download

```
Today

↓ Download       2.8 GB
↑ Upload         420 MB
Total            3.2 GB
```

### Menu bar

Roundtrip should live primarily in the macOS menu bar.

---

# 4. V1 Non-Goals

Do **not** build these initially:

- Account system
- Cloud sync
- iCloud sync
- Mobile app
- Cross-platform support
- VPN monitoring
- Per-application usage
- Packet inspection
- Speed testing
- Network diagnostics
- ISP integration
- Router integration
- Data usage prediction
- Data sharing
- Social features

These would significantly increase complexity without improving the core product.

---

# 5. Primary User Flow

```
Install Roundtrip
       ↓
Grant required permissions
       ↓
Roundtrip starts monitoring
       ↓
User connects to WiFi A
       ↓
Roundtrip detects WiFi A
       ↓
Traffic counters are sampled
       ↓
Usage attributed to WiFi A
       ↓
User switches to WiFi B
       ↓
Roundtrip detects network change
       ↓
Previous session closed
       ↓
New session created for WiFi B
       ↓
Usage attributed to WiFi B
```

The user shouldn't need to manually tell Roundtrip which network they're using.

---

# 6. Information Architecture

Keep it very small.

```
Roundtrip
│
├── Overview
│
├── Networks
│   ├── WiFi A
│   ├── WiFi B
│   └── Other
│
├── History
│
└── Settings
```

I'd actually avoid making these separate navigation sections in V1.

The main window can contain:

```
Overview
    ↓
Network breakdown
    ↓
Usage chart
    ↓
Recent activity
```

Clicking a network opens its detail view.

---

# 7. Main Dashboard

### Header

```
Roundtrip

WiFi A
Connected
```

### Usage summary

```
Today

3.24 GB
↓ 2.81 GB    ↑ 430 MB
```

### Period selector

```
Today   Week   Month
```

### Chart

Usage over time.

For example:

```
3 GB ┤                   ╭─╮
     │            ╭──────╯ │
2 GB ┤      ╭─────╯        │
     │ ╭────╯              ╰─╮
1 GB ┤─╯                      ╰──
     └───────────────────────────
       6am  9am  12pm  3pm  6pm
```

### Network breakdown

```
Networks

WiFi A                         2.41 GB
██████████████████████

WiFi B                         680 MB
██████

Other                           150 MB
██
```

---

# 8. Network Detail

Clicking **WiFi A**:

```
WiFi A

Connected
Last connected 2 minutes ago

Today
2.41 GB

Download
2.08 GB

Upload
330 MB
```

Then:

```
Usage

Today
Week
Month
```

And the historical graph.

---

# 9. Menu Bar Experience

This is arguably the most important UI.

The menu bar icon should be subtle.

Click:

```
┌────────────────────────────┐
│ WiFi A                     │
│ Connected                  │
│                            │
│ 2.41 GB today              │
│                            │
│ ↓ 2.08 GB                  │
│ ↑ 330 MB                   │
│                            │
│ ────────────────────────── │
│                            │
│ WiFi A       2.41 GB       │
│ WiFi B       680 MB        │
│                            │
│ View Details               │
│ Settings                   │
│ Quit Roundtrip             │
└────────────────────────────┘
```

Don't turn the menu bar into a miniature dashboard.

It should answer:

**"How much have I used?"**

Everything else belongs in the main window.

---

# 10. Engineering Architecture

I strongly recommend:

### Language

**Swift**

### UI

**SwiftUI**

### macOS APIs

Use native frameworks wherever possible.

```
SwiftUI
   │
   ├── MenuBarExtra
   │
   ├── Main Window
   │
   └── Settings
        │
        ▼
Application Services
        │
        ├── NetworkMonitor
        ├── UsageMonitor
        ├── SessionManager
        ├── UsageAggregator
        └── Persistence
                │
                ▼
              SQLite
```

---

# 11. Core Components

## NetworkMonitor

Responsible for:

- Detecting current network
- Detecting SSID
- Detecting connection/disconnection
- Detecting network transitions

Conceptually:

```
NetworkMonitor
       │
       ├── currentNetwork
       ├── currentSSID
       ├── interface
       └── connectionState
```

---

## UsageMonitor

Responsible for reading network interface counters.

It should expose:

```
bytesReceived
bytesSent
```

The important thing is that these are **cumulative system counters**.

Roundtrip doesn't need to count individual packets.

Instead:

```
Sample A
RX = 10 GB
TX = 2 GB

Sample B
RX = 10.2 GB
TX = 2.1 GB

Difference

RX = 200 MB
TX = 100 MB
```

That difference becomes the usage attributed to the active network.

---

# 12. SessionManager

This is one of the most important components.

A session represents:

```
WiFi A
09:32 → 12:14
Downloaded: 1.82 GB
Uploaded: 210 MB
```

When the network changes:

```
WiFi A
      ↓
session ends

WiFi B
      ↓
new session begins
```

This makes attribution much easier.

---

# 13. Data Model

I'd keep the database extremely simple.

### Network

```
Network
------
id
ssid
firstSeen
lastSeen
```

### Session

```
Session
-------
id
networkId
startedAt
endedAt
bytesDownloaded
bytesUploaded
```

### UsageSample

Potentially:

```
UsageSample
-----------
id
sessionId
timestamp
bytesDownloaded
bytesUploaded
```

However, you may not even need to persist every sample.

A better approach for V1 is:

```
Session
-------
networkId
startedAt
endedAt
downloadedBytes
uploadedBytes
```

Then aggregate sessions into time periods.

This keeps the database tiny.

---

# 14. Sampling Strategy

Don't continuously monitor packets.

Sample the system counters periodically.

Something like:

**Every 5-15 seconds.**

For each sample:

```
current interface
current RX
current TX
current network
```

Calculate:

```
deltaRX = currentRX - previousRX
deltaTX = currentTX - previousTX
```

Then:

```
session.download += deltaRX
session.upload += deltaTX
```

### Important edge case

Counters can reset.

For example:

```
Previous: 100 GB
Current: 3 MB
```

Never interpret that as:

```
-99.997 GB
```

Instead detect counter resets/interface changes and establish a new baseline.

---

# 15. Network Attribution

The fundamental algorithm:

```
1. Detect current network.
2. Read current interface counters.
3. Compare with previous counters.
4. Calculate delta.
5. Attribute delta to current network.
6. Store/update current session.
7. Repeat.
```

When network changes:

```
Close current session
Create new session
Reset counter baseline
Start tracking again
```

This is the heart of Roundtrip.

---

# 16. Time Aggregation

Don't store:

```
todayUsage
weeklyUsage
monthlyUsage
```

Those values become stale.

Store **raw session data** and calculate:

```
Today
WHERE timestamp >= startOfToday

Week
WHERE timestamp >= startOfWeek

Month
WHERE timestamp >= startOfMonth
```

This gives you flexibility later.

You can add:

- custom ranges
- yearly views
- historical comparisons

without changing your underlying data model.

---

# 17. Storage

I'd use **SQLite**.

No backend.

No API.

No cloud database.

No authentication.

Something like:

```
~/Library/Application Support/Roundtrip/
    roundtrip.sqlite
```

The database should be completely local.

For your first version, Apple's native SQLite support or a lightweight Swift SQLite wrapper is sufficient.

---

# 18. Background Operation

Roundtrip needs to continue monitoring while the UI is closed.

Architecture:

```
macOS
 │
 ▼
Roundtrip background process
 │
 ├── NetworkMonitor
 ├── UsageMonitor
 └── SessionManager
        │
        ▼
      SQLite
```

The SwiftUI UI simply reads from that state.

The application should launch automatically at login.

Use a macOS login item rather than making the user manually launch it every time.

---

# 19. Accuracy Considerations

This deserves explicit attention in the engineering spec.

Roundtrip is measuring **Mac network interface traffic**, not the ISP's billing meter.

Therefore:

```
Roundtrip
≈
Data transferred by Mac
```

It might differ from:

```
ISP/router reported usage
```

because of:

- Other devices using the same WiFi
- Router overhead
- Network protocol overhead
- VPN traffic
- Background system activity
- Other network interfaces
- Measurement timing

The UI should eventually make this clear.

Something like:

> Usage is measured on this Mac and may differ from your provider's usage.

---

# 20. Handling Multiple Network Interfaces

Don't assume WiFi is always `en0`.

The app should identify the active interface dynamically.

Potential interfaces include:

```
WiFi
Ethernet
USB tethering
Thunderbolt networking
VPN
```

For V1, the UI can focus on WiFi while the architecture remains interface-agnostic.

I'd model the connection as:

```
NetworkConnection
    interface
    networkIdentifier
    displayName
```

rather than hardcoding "WiFi."

---

# 21. Design Direction

I'd make Roundtrip feel like a **native Mac utility**, not another SaaS dashboard.

### Personality

- Quiet
- Precise
- Technical
- Minimal
- Calm
- Slightly playful, but not cute

Think:

**Activity Monitor × Arc × native macOS Settings**

Not:

**Linear × Stripe dashboard**

---

# 22. Visual Language

### Typography

Use **SF Pro**.

Don't use Inter unless there's a strong reason.

For a native Mac utility, SF Pro will look significantly more natural.

### Colors

Use the macOS semantic colors rather than hardcoded colors wherever possible.

For example:

- Primary text
- Secondary text
- Tertiary text
- System background
- Secondary background
- Separator
- System accent

This gives you automatic dark mode support.

---

# 23. Layout

Use generous whitespace.

Something approximately:

```
┌────────────────────────────────────────────┐
│                                            │
│  Overview                        WiFi A ●  │
│                                            │
│  3.24 GB                                   │
│  Today                                      │
│                                            │
│  ↓ 2.81 GB        ↑ 430 MB                 │
│                                            │
│  ────────────────────────────────────────   │
│                                            │
│  Usage                                      │
│                                            │
│       ╭────╮                               │
│  ╭────╯    ╰──────╮                        │
│──╯                ╰────────                 │
│                                            │
│  Today    Week    Month                    │
│                                            │
│  Networks                                  │
│                                            │
│  WiFi A                         2.41 GB     │
│  WiFi B                          680 MB     │
│  Other                           150 MB     │
│                                            │
└────────────────────────────────────────────┘
```

Avoid cards everywhere.

Use **sections, separators, typography and spacing** instead.

That will feel much more Mac-native.

---

# 24. Network Visualization

For the network breakdown, don't make every network a card.

Use rows:

```
WiFi A                 2.41 GB
WiFi B                 680 MB
Mobile Hotspot         220 MB
```

Each row can have:

- Network icon
- Network name
- Usage
- Relative usage bar
- Chevron

Clicking opens detail.

---

# 25. Charts

Don't overdo charts.

The most useful visualization is:

### Usage over time

For daily:

```
Usage
3GB ┤
    │             ╭─╮
2GB ┤       ╭─────╯ ╰─╮
    │   ╭───╯          ╰─
1GB ┤───╯
    └────────────────────
       6   9   12   3   6
```

For weekly/monthly, switch the granularity automatically.

Daily:

**hourly**

Weekly:

**daily**

Monthly:

**daily or weekly**

---

# 26. Empty States

Keep them extremely simple.

### No usage yet

**Nothing to see yet**

> Roundtrip will start tracking once you connect to a network.

### No network history

**No networks tracked**

> Connect to a WiFi network to start building your usage history.

Don't use huge illustrations.

---

# 27. Settings

V1 settings should be tiny.

```
Settings

General

Launch Roundtrip at login       [on]

Usage

Sampling interval               10 seconds

Data

Keep usage history              Forever

                           Clear History
```

Potential future:

```
Notifications

Notify me when:
[ ] Daily usage exceeds 5 GB
[ ] Monthly usage exceeds 100 GB
```

---

# 28. Data Limits

This is a very natural V2 feature.

Users could define:

```
WiFi A

Monthly limit
100 GB

Used
64.2 GB

Remaining
35.8 GB
```

Then:

```
64%
████████████████░░░░░░░░
```

This is probably the first major feature I'd add after MVP.

---

# 29. Future Feature: Data Budgets

Eventually Roundtrip could become:

> **Your Mac's data budget manager.**

Example:

```
WiFi A

Monthly allowance
100 GB

Used
64.2 GB

Projected
92.4 GB

Remaining
35.8 GB
```

And:

> At your current usage, you'll use approximately 92 GB this month.

That's much more useful than simply reporting historical numbers.

---

# 30. Technical Risks

### Risk 1: Network switching

The biggest accuracy concern.

Need robust handling for:

- WiFi → WiFi
- WiFi → Ethernet
- WiFi → offline
- Sleep → wake
- VPN enabled/disabled
- Interface changes

### Risk 2: Counter resets

Handle system counter resets gracefully.

### Risk 3: Sleep

macOS can suspend the app.

On wake:

```
re-read current network
re-read counters
establish new baseline
resume session
```

### Risk 4: Multiple interfaces

Don't assume one interface.

### Risk 5: Permissions

Network information access can vary by macOS version.

The first-run experience needs to clearly explain any permission required.

---

# 31. MVP Milestones

## Phase 1: Network detection

Build:

- Swift macOS app
- Detect active network
- Detect SSID
- Detect connection/disconnection
- Log network changes

**Goal:**

```
Connected to WiFi A
Disconnected from WiFi A
Connected to WiFi B
```

---

## Phase 2: Usage monitoring

Implement:

- Interface counters
- Sampling
- RX/TX deltas
- Counter reset handling

**Goal:**

```
WiFi A
↓ 1.2 GB
↑ 140 MB
```

---

## Phase 3: Persistence

Implement:

- SQLite
- Sessions
- Network history
- App restart recovery

**Goal:**

Close and reopen Roundtrip and the data remains intact.

---

## Phase 4: Aggregation

Implement:

- Today
- Week
- Month
- Network totals
- Download/upload totals

---

## Phase 5: UI

Build:

- Menu bar
- Popover
- Main window
- Network detail
- Chart
- Settings

---

## Phase 6: Reliability

Test:

- Sleep/wake
- Network switching
- WiFi disconnect
- WiFi reconnect
- Mac restart
- VPN
- Ethernet
- Large transfers
- Long-running sessions

---

# 32. Suggested Project Structure

I'd keep the Swift project clean but not over-engineered.

```
Roundtrip/
│
├── App/
│   ├── RoundtripApp
│   └── AppState
│
├── Features/
│   ├── Overview/
│   ├── NetworkDetail/
│   ├── Settings/
│   └── MenuBar/
│
├── Services/
│   ├── NetworkMonitor
│   ├── UsageMonitor
│   ├── SessionManager
│   └── UsageAggregator
│
├── Persistence/
│   ├── Database
│   ├── NetworkRepository
│   └── SessionRepository
│
├── Models/
│   ├── Network
│   ├── Session
│   └── UsagePeriod
│
└── Utilities/
```

Don't introduce a massive architecture like Clean Architecture or TCA for this.

It's a small utility.

**SwiftUI + Observable state + services + SQLite is enough.**

---

# 33. Definition of Done

Roundtrip MVP is complete when:

- [ ] App runs as a macOS menu bar application
- [ ] Detects the current WiFi
- [ ] Detects WiFi changes
- [ ] Tracks download usage
- [ ] Tracks upload usage
- [ ] Attributes traffic to the correct network
- [ ] Persists usage locally
- [ ] Survives app restarts
- [ ] Handles sleep/wake
- [ ] Displays current session usage
- [ ] Displays daily usage
- [ ] Displays weekly usage
- [ ] Displays monthly usage
- [ ] Shows network breakdown
- [ ] Shows download/upload split
- [ ] Supports light/dark macOS appearance
- [ ] Launches at login
- [ ] Has no account or cloud dependency

---

# 34. What I'd Build First

Don't start with the dashboard.

The **first technical milestone should literally be a blank Mac app that prints this to the console:**

```
10:31:02
Network: WiFi A
Interface: en0
RX: 12.42 GB
TX: 1.82 GB

10:31:12
Network: WiFi A
Interface: en0
RX: 12.45 GB
TX: 1.83 GB

Delta
↓ 30 MB
↑ 10 MB
```
