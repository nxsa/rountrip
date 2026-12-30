# Roundtrip Design System

## Source of Truth

The Pencil design is the visual source of truth for Roundtrip.

When implementing a screen, match the Pencil design as closely as possible before introducing implementation-specific changes.

Do not redesign, simplify, or reinterpret the interface without a clear technical reason.

## Platform

Roundtrip is a native macOS application.

Use SwiftUI and native macOS conventions.

Do not make the interface resemble a web application.

## Visual Personality

- Quiet
- Focused
- Precise
- Refined
- Minimal
- Technical
- Calm

## Visual identity

[Roundtrip’s mark](Assets/Identity.png) pairs a blue download arrow with a teal upload arrow. Keep the open center and the gap between the arrows visible at small sizes. The navy background belongs to the app icon. Interface controls continue to use the system accent.

Edit the layered artwork in [Icon Composer](Assets/Roundtrip.icon). Refresh the checked-in `Assets/Roundtrip.icns` fallback from the macOS asset compiler when the artwork changes. The menu bar uses the monochrome template in `RoundtripMark.swift` for daily total and icon-only modes. Preserve directional rate symbols and warning states.

## Typography

Use the macOS system font / SF Pro.

Prefer typography, spacing, and hierarchy over decorative styling.

## Color

Use macOS semantic system colors.

Support automatic light/dark appearance.

Avoid hardcoded colors where a semantic system color exists.

## Spacing

Use a consistent spacing scale:

4
8
12
16
20
24
32
40

Primary layouts should generally use 16-24px spacing.

## Corners

Use subtle 6-8px corner radii.

Avoid large rounded cards and excessive pill-shaped controls.

## Borders

Use subtle separators and borders.

Do not outline every component.

## Shadows

Use shadows sparingly.

Prefer native macOS surfaces and materials.

## Components

Prefer native SwiftUI/macOS components.

Use SF Symbols for icons.

Reusable components should be created when they represent meaningful repeated UI patterns.

Likely components include:

- UsageSummary
- PeriodSelector
- UsageChart
- NetworkRow
- NetworkList
- StatusIndicator
- EmptyState
- MenuBarPopover

## Layout

Avoid excessive cards.

Use:

- Typography
- Spacing
- Grouping
- Separators
- Native surfaces

to establish hierarchy.

## Motion

Use subtle transitions only.

Avoid decorative animation and excessive movement.

## Accessibility

Support:

- Keyboard navigation
- VoiceOver
- Sufficient contrast
- Accessible chart values
- System appearance
- Appropriate text scaling

## Implementation Rule

When Pencil and implementation differ, fix the implementation rather than changing the design unless the design is technically impossible or conflicts with native macOS behavior.
