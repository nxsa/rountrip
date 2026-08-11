# Roundtrip

## macOS Network Data Usage Monitor

### Design Specification

## 1. Product

Roundtrip is a native macOS utility that monitors network data usage and attributes that usage to individual WiFi networks.

The core question Roundtrip answers is:

> How much data have I used on this network?

The product should feel like a small, highly polished macOS utility rather than a conventional analytics dashboard.

---

## 2. Design Principles

### Quiet

Roundtrip should stay out of the user's way. It primarily lives in the menu bar and should not constantly demand attention.

### Precise

Information should be clear, numerical, and easy to scan.

### Native

The interface should feel like it belongs on macOS. Use system conventions instead of recreating web-app patterns.

### Focused

There should be very little unnecessary UI. Usage, networks, history, and settings are the core product.

### Refined

The visual design should feel polished without being ornamental.

### Fast

Every interaction should feel immediate.

---

## 3. Visual Personality

Roundtrip should feel:

* Quiet
* Focused
* Precise
* Technical
* Refined
* Minimal
* Calm
* Native
* Slightly utilitarian

Avoid making it feel:

* Corporate
* SaaS-like
* Gamified
* Overly futuristic
* Overly colorful
* Dashboard-heavy
* Developer-tool-like

Reference the visual restraint of native macOS utilities and products such as Activity Monitor and System Settings.

---

# 4. Platform

Target:

* macOS
* Desktop-first
* Native SwiftUI interface
* Menu bar application
* Automatic light/dark appearance based on macOS

Do not design this like a responsive web application.

---

# 5. Typography

Use the macOS system font, SF Pro.

Hierarchy should primarily come from:

1. Size
2. Weight
3. Spacing
4. Contrast

Avoid relying heavily on color to create hierarchy.

### Suggested hierarchy

Large usage number:

* 32-48px
* Semibold
* Tight tracking

Page title:

* 20-24px
* Semibold

Section title:

* 13-15px
* Medium/Semibold

Primary body:

* 13-15px

Secondary information:

* 11-13px

Network usage values:

* 13-15px
* Medium
* Tabular numerals where appropriate

---

# 6. Color

Use macOS semantic system colors rather than a large custom palette.

Primary:

* System background
* Secondary system background
* Tertiary system background
* Primary label
* Secondary label
* Tertiary label
* Separator
* System accent

The app should automatically adapt between light and dark mode.

Do not introduce a large branded color palette.

Usage should generally remain neutral.

Use accent color sparingly for:

* Selected controls
* Active navigation
* Interactive elements
* Current network state
* Chart emphasis

---

# 7. Surfaces

Avoid excessive cards.

The interface should primarily use:

* Backgrounds
* Grouped sections
* Separators
* Spacing
* Typography

Cards should only be used when there is a clear grouping benefit.

Avoid:

* Floating card grids
* Heavy shadows
* Glassmorphism everywhere
* Gradient backgrounds
* Excessive borders

Subtle shadows and borders are acceptable where they help establish hierarchy.

---

# 8. Window

The main application window should feel like a compact native utility.

Recommended starting size:

Width:
760-900px

Height:
560-680px

The layout should remain comfortable when resized.

Use:

* Native macOS window chrome
* Native toolbar where appropriate
* 6-8px corner radius for custom surfaces
* Comfortable spacing
* Strong alignment

Do not create a huge full-screen dashboard.

---

# 9. Information Architecture

Keep the information architecture intentionally small.

## Primary areas

### Overview

The default screen.

Shows:

* Current network
* Current usage
* Usage over time
* Network breakdown

### Networks

A list of known networks.

Each network can be opened to see detailed usage.

### Settings

Application preferences and data controls.

---

# 10. Overview

The Overview is the main application screen.

Structure:

```text
Overview

WiFi A
Connected

3.24 GB
Today

↓ 2.81 GB    ↑ 430 MB

Usage
[chart]

Today   Week   Month

Networks

WiFi A                 2.41 GB
WiFi B                  680 MB
Mobile Hotspot          220 MB
```

The usage number should be the dominant visual element.

---

# 11. Current Network Header

At the top of the Overview:

Network icon

WiFi A

Connected

The current network should be visually distinguishable but subtle.

Do not use a large green status badge.

A small system-colored status indicator is sufficient.

Example:

WiFi icon + WiFi A + small connected indicator

---

# 12. Usage Summary

The usage summary should be the most prominent component.

Example:

```text
Today

3.24 GB

↓ 2.81 GB
↑ 430 MB
```

The total should dominate.

Download and upload should be secondary.

Use recognizable symbols:

↓ Download
↑ Upload

Avoid excessive labels and visual decoration.

---

# 13. Time Period Selector

Use a compact segmented control:

```text
Today    Week    Month
```

The selected period controls:

* Main usage number
* Chart
* Network totals

The control should feel native and compact.

Do not use large tabs.

---

# 14. Usage Chart

The chart should show usage over time.

Use a single primary visualization.

Avoid:

* Pie charts
* Donut charts
* Multiple competing charts
* Decorative graphs

### Daily

Use hourly granularity.

### Weekly

Use daily granularity.

### Monthly

Use daily or weekly granularity depending on available data.

The chart should support:

* Hover
* Tooltip
* Exact usage value
* Time label
* Download/upload information if appropriate

The chart should be visually quiet.

Use subtle grid lines and labels.

---

# 15. Network Breakdown

The network breakdown answers:

> Which networks are responsible for my usage?

Use rows rather than cards.

Example:

```text
Networks

WiFi A                    2.41 GB
WiFi B                     680 MB
Mobile Hotspot             220 MB
```

Each row can contain:

* Network icon
* Network name
* Usage
* Relative usage indicator
* Chevron

The current network may have a subtle active indicator.

---

# 16. Network Usage Indicator

A small horizontal usage bar can communicate relative usage.

Example:

```text
WiFi A
██████████████████████       2.41 GB

WiFi B
██████                        680 MB

Mobile Hotspot
██                            220 MB
```

Keep these indicators subtle.

They should support the numbers, not replace them.

---

# 17. Network Detail

Selecting a network opens its detail view.

Example:

```text
WiFi A

Connected

Last connected
2 minutes ago

Today

2.41 GB

↓ 2.08 GB
↑ 330 MB

Usage

[chart]

Today   Week   Month
```

The detail view should remain focused on that network.

Do not introduce unnecessary network diagnostics.

---

# 18. Menu Bar Experience

The menu bar is the most important interaction in Roundtrip.

The user should be able to check usage without opening the main application.

Menu bar icon:

* Small
* Native
* Simple
* SF Symbol where appropriate

Clicking it opens a compact popover.

---

# 19. Menu Bar Popover

Recommended structure:

```text
WiFi A
Connected

2.41 GB today

↓ 2.08 GB
↑ 330 MB

----------------------------

WiFi A                  2.41 GB
WiFi B                   680 MB

----------------------------

View Details
Settings
Quit Roundtrip
```

The popover should answer the user's immediate question within a few seconds.

Do not reproduce the full Overview UI here.

---

# 20. Menu Bar States

### Connected

```text
WiFi A
Connected
```

### Disconnected

```text
Not connected
```

### Tracking

The current usage should update without causing distracting visual changes.

### No data

```text
No usage yet

Roundtrip will start tracking once
you connect to a network.
```

---

# 21. Networks Screen

The Networks screen shows known networks.

Example:

```text
Networks

WiFi A
2.41 GB today
Last used 2 minutes ago

WiFi B
680 MB today
Last used yesterday

Mobile Hotspot
220 MB today
Last used Monday
```

Each network should be represented as a compact row.

---

# 22. Settings

Keep V1 settings extremely small.

## General

Launch Roundtrip at login
[Toggle]

## Usage

Sampling interval
10 seconds

## Data

Keep history
Forever

Clear History

Avoid building a complex settings interface.

---

# 23. Empty States

Empty states should be small and quiet.

### No usage

Title:

Nothing to see yet

Description:

Roundtrip will start tracking once you connect to a network.

### No networks

Title:

No networks tracked

Description:

Connect to a WiFi network to start building your usage history.

Do not use large illustrations.

If an illustration is used, it should be tiny, abstract, and secondary to the message.

---

# 24. Error States

Errors should be factual and non-alarming.

Example:

Unable to monitor network usage

Roundtrip couldn't access the network statistics required for tracking.

Provide a clear action if one exists.

Avoid dramatic error styling.

---

# 25. Loading States

Roundtrip should avoid unnecessary loading screens.

Prefer:

* Skeleton values
* Subtle progress indicators
* Existing data while new data loads

The app should feel instant.

---

# 26. Motion

Motion should be subtle.

Use motion for:

* Popover opening
* View transitions
* Selection changes
* Chart interaction
* Updating values

Avoid:

* Bouncy animations
* Large transitions
* Decorative animation
* Excessive scaling
* Attention-grabbing effects

The interface should feel fast rather than animated.

---

# 27. Icons

Use SF Symbols.

Potential icons:

* Wi-Fi
* Arrow.down
* Arrow.up
* Chart
* Gear
* Chevron.right
* Clock
* Trash
* Power
* Circle.fill

Avoid introducing a custom icon library unless there is a specific need.

---

# 28. Accessibility

Roundtrip should support macOS accessibility conventions.

Requirements:

* Keyboard navigation
* VoiceOver labels
* Sufficient contrast
* Do not rely on color alone
* Interactive rows must be accessible
* Charts should expose their values through accessible labels
* Respect system appearance
* Respect system text size where practical

---

# 29. Responsive Behaviour

The application should support window resizing.

At smaller widths:

* Reduce horizontal spacing
* Maintain hierarchy
* Keep usage summary prominent
* Allow network names to truncate
* Preserve readable chart dimensions

At larger widths:

* Do not stretch content excessively
* Keep a comfortable maximum content width
* Use whitespace rather than filling the screen

---

# 30. Visual Density

Target:

Comfortable density.

Not:

* Dense like Activity Monitor
* Spacious like a marketing website

The interface should feel efficient but breathable.

Recommended spacing scale:

4
8
12
16
20
24
32
40

Use 16-24px as the dominant spacing range.

---

# 31. Corners & Borders

Use subtle rounding.

Recommended:

6-8px radius.

Avoid:

* 16-24px card radius
* Pill-shaped everything
* Excessive rounded containers

Borders should be subtle and primarily used for:

* Separators
* Controls
* Input fields
* Selected states

---

# 32. Shadows

Use shadows sparingly.

The primary UI should not depend on shadows.

Use them only where necessary to distinguish:

* Popovers
* Floating panels
* Custom overlays

Prefer native macOS materials and system surfaces.

---

# 33. Dark Mode

Dark mode should not simply invert the light theme.

Use native macOS semantic colors.

Dark mode should maintain:

* Strong text hierarchy
* Clear separators
* Subtle surfaces
* Comfortable contrast
* Restrained accent color

Avoid pure black backgrounds.

---

# 34. Design System

Define a small token set.

### Typography

* Display
* Title
* Section
* Body
* Caption
* Numeric

### Spacing

* 4
* 8
* 12
* 16
* 20
* 24
* 32
* 40

### Radius

* 6
* 8

### Colors

Prefer system semantic colors over custom tokens.

### Components

Only create components where reuse is clear:

* NetworkRow
* UsageSummary
* PeriodSelector
* UsageChart
* NetworkList
* StatusIndicator
* MenuBarPopover
* EmptyState

---

# 35. Component Philosophy

Do not create a huge component library.

Roundtrip is a small application.

Components should exist because they:

* Recur
* Encapsulate meaningful behavior
* Improve consistency
* Simplify the main views

Avoid abstracting simple one-off UI unnecessarily.

---

# 36. Core Screens To Design

The design should include these screens:

1. Menu Bar Popover
2. Overview
3. Network Detail
4. Networks
5. Settings
6. Empty State
7. Disconnected State
8. Error State

For each screen, provide:

* Light mode
* Dark mode
* Normal state
* Relevant empty/error states
* Hover states
* Selected states
* Keyboard focus states

---

# 37. Primary Prototype Flow

Prototype this exact flow:

```text
Menu Bar
    ↓
Open Popover
    ↓
View today's usage
    ↓
Click View Details
    ↓
Overview
    ↓
Select Week
    ↓
View usage chart
    ↓
Click WiFi A
    ↓
Network Detail
    ↓
Return to Overview
    ↓
Open Settings
```

This is the most important flow to validate.

---

# 38. Design Generation Prompt

Use the following as the design-generation brief:

Design a polished native macOS utility called Roundtrip.

Roundtrip monitors network data usage and attributes usage to individual WiFi networks.

The product should feel like a native macOS utility, not a web dashboard.

Visual personality: quiet, focused, precise, technical, refined, minimal, calm.

Use SF Pro / the macOS system font. Follow macOS semantic colors and automatically support light and dark appearance.

Use subtle 6-8px corner radii, restrained borders, minimal shadows, comfortable spacing, and native macOS visual conventions.

Avoid excessive cards, gradients, glassmorphism, large illustrations, oversized rounded containers, colorful dashboards, and SaaS-style UI patterns.

The main Overview screen should show:

* Current WiFi network and connection status
* Large total data usage
* Download and upload breakdown
* Today / Week / Month segmented control
* A clean usage-over-time chart
* Network breakdown showing usage per network

The menu bar popover is the primary interaction and should be compact. It should show the current network, connection state, today's usage, download/upload totals, a small network breakdown, View Details, Settings, and Quit.

Network detail views should show the selected network, connection status, usage totals, download/upload split, time period selector, and usage chart.

Settings should be minimal and contain launch-at-login, sampling interval, history retention, and clear history.

Design all major states including connected, disconnected, no data, no networks, loading, and error.

Use SF Symbols for icons.

The result should feel like something Apple could ship as a small first-party utility: understated, highly legible, efficient, and polished.
