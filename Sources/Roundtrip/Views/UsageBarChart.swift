import Accessibility
import Charts
import RoundtripCore
import SwiftUI

struct UsageBarChart: View {
    let points: [UsageChartPoint]
    let granularity: UsageChartGranularity
    @Binding var selectedDate: Date?
    let plotHeight: CGFloat
    var compact = false
    var title: String?

    @Environment(\.roundtripTextSize) private var textSize
    @Environment(\.accessibilityDifferentiateWithoutColor) private var patterns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dateChange) private var change
    @FocusState private var focused: Bool
    @State private var inspection = PlotInspection()
    @State private var filter = TrafficFilter.both

    var body: some View {
        let plot = UsagePlot(points: points, granularity: granularity, filter: filter, now: Date())
        VStack(alignment: .leading, spacing: 8) {
            if compact {
                HStack {
                    Text("Hourly usage")
                        .roundtripFont(.caption, weight: .semibold)
                    Spacer(minLength: 4)
                    Text("Peak \(UsagePlot.bytes(plot.peak))")
                        .roundtripFont(.caption)
                        .foregroundStyle(RoundtripPalette.textSecondary)
                        .monospacedDigit()
                }
            } else {
                header
            }
            HStack(alignment: .top, spacing: 8) {
                if !compact { levels(plot.peak) }
                VStack(spacing: 5) {
                    interactivePlot(plot)
                        .frame(height: plotHeight)
                    axis
                }
            }
        }
        .onChange(of: points.map(\.date)) { _ in
            inspection = PlotInspection()
            if plot.index(of: selectedDate) == nil { selectedDate = nil }
        }
        .onChange(of: focused) { focus in
            inspection.keyboard = focus && selectedDate == nil ? plot.move(from: nil, by: 0) : nil
        }
    }

    private var header: some View {
        HStack {
            Text(title ?? (granularity == .hourly ? "Hourly usage" : "Daily usage"))
                .roundtripFont(.subheadline, weight: .semibold)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            HStack(spacing: 2) {
                ForEach(TrafficFilter.allCases, id: \.self) { item in
                    Button {
                        filter = item
                    } label: {
                        HStack(spacing: 5) {
                            if item != .both {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(item == .download ? RoundtripPalette.chartBarMuted : RoundtripPalette.green)
                                    .frame(width: 9, height: 9)
                                    .overlay { if patterns && item == .upload { Hatching() } }
                            }
                            Text(item.rawValue)
                                .roundtripFont(.caption, weight: .medium)
                        }
                        .padding(.horizontal, 8)
                        .frame(minHeight: 24)
                        .background(filter == item ? RoundtripPalette.control : .clear, in: Capsule())
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(FeedbackButtonStyle(radius: 14))
                    .help(item == .both ? "Show download and upload" : "Show \(item.rawValue.lowercased()) only")
                    .accessibilityAddTraits(filter == item ? .isSelected : [])
                }
            }
        }
    }

    private func levels(_ peak: UInt64) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            if peak > 0 {
                Text(UsagePlot.bytes(peak))
                Spacer()
                if peak > 1 {
                    Text(UsagePlot.bytes(peak / 2))
                    Spacer()
                }
            } else {
                Spacer()
            }
            Text("0 B")
        }
        .roundtripFont(.caption)
        .monospacedDigit()
        .foregroundStyle(RoundtripPalette.textSecondary)
        .fixedSize(horizontal: true, vertical: false)
        .frame(height: plotHeight)
        .accessibilityHidden(true)
    }

    private func interactivePlot(_ plot: UsagePlot) -> some View {
        let active = inspection.active(pin: selectedDate)
        let index = plot.index(of: active)
        return GeometryReader { proxy in
            let size = proxy.size
            let step = size.width / CGFloat(max(points.count, 1))
            ZStack(alignment: .topLeading) {
                grid(plot, size: size, step: step)
                if compact {
                    compactBars(plot, step: step)
                } else {
                    ZStack {
                        DashboardBars(plot: plot, patterns: patterns, step: step)
                            .id(PlotShape(granularity: granularity, slots: points.count))
                            .transition(.opacity)
                    }
                    .animation(reduceMotion ? nil : (change.crossfade ? RoundtripMotion.crossfade : RoundtripMotion.period),
                               value: change.revision)
                }
                if let position = plot.currentPosition {
                    nowMarker(x: step * position, size: size)
                }
                if let index {
                    let center = (CGFloat(index) + 0.5) * step
                    Rectangle().fill(RoundtripPalette.textPrimary.opacity(0.09))
                        .frame(width: step).offset(x: center - step / 2)
                    Rectangle().fill(RoundtripPalette.textPrimary.opacity(0.65))
                        .frame(width: 1).offset(x: center)
                }
                ZStack {
                    if let index {
                        let center = (CGFloat(index) + 0.5) * step
                        readout(plot, point: points[index])
                            .frame(maxWidth: .infinity, alignment: center < size.width / 2 ? .trailing : .leading)
                            .padding(4)
                            .transition(.opacity)
                    }
                }
                .animation(reduceMotion ? nil : RoundtripMotion.inspection, value: index != nil)
                .id(points.first?.date)
                .allowsHitTesting(false)
            }
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { tap in
                guard let date = plot.date(at: tap.location.x / size.width) else { return }
                focused = true
                selectedDate = inspection.toggle(date, pin: selectedDate)
            })
            .onContinuousHover(coordinateSpace: CoordinateSpace.local) { phase in
                switch phase {
                case .active(let location):
                    inspection.hover = plot.date(at: location.x / size.width)
                    inspection.keyboard = nil
                case .ended: inspection.hover = nil
                }
            }
        }
        .focusable(!plot.elapsed.isEmpty)
        .focused($focused)
        .onMoveCommand { direction in
            if direction == .left || direction == .right {
                move(plot, by: direction == .left ? -1 : 1)
            }
        }
        .onExitCommand {
            inspection = PlotInspection()
            selectedDate = nil
        }
        .plotReturn(focused: focused) {
            let target = active ?? plot.move(from: nil, by: 0)
            selectedDate = inspection.toggle(target, pin: selectedDate)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityChartDescriptor(UsageGraph(plot: plot))
        .accessibilityLabel(plot.summary)
        .accessibilityValue(index.map { plot.intervalLabel(points[$0]) + ", " + plot.reading(points[$0]) } ?? "")
        .accessibilityHint("Use the arrow keys to inspect intervals, Return to pin and Escape to clear.")
        .accessibilityAdjustableAction { direction in
            move(plot, by: direction == .increment ? 1 : -1)
        }
    }

    private func move(_ plot: UsagePlot, by delta: Int) {
        let date = inspection.active(pin: selectedDate)
        inspection = PlotInspection(keyboard: plot.move(from: date, by: delta))
    }

    private func grid(_ plot: UsagePlot, size: CGSize, step: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Path { path in
                for fraction in compact || plot.peak < 2 ? [0.0, 1.0] : [0.0, 0.5, 1.0] {
                    let y = size.height * fraction
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                }
            }
            .stroke(RoundtripPalette.separator, lineWidth: 1)
            if let index = plot.currentIndex {
                let x = step * CGFloat(index + 1)
                Rectangle().fill(RoundtripPalette.control.opacity(0.4))
                    .frame(width: max(0, size.width - x)).offset(x: x)
            }
        }
        .accessibilityHidden(true)
    }

    private func nowMarker(x: CGFloat, size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
            }
            .stroke(RoundtripPalette.textPrimary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            Text("Now")
                .roundtripFont(.caption, weight: .medium)
                .foregroundStyle(RoundtripPalette.textPrimary)
                .padding(.horizontal, 4)
                .background(.regularMaterial, in: Capsule())
                .frame(width: 44)
                .offset(x: x + 44 <= size.width ? x : x - 44, y: 2)
        }
        .accessibilityHidden(true)
    }

    private func compactBars(_ plot: UsagePlot, step: CGFloat) -> some View {
        let peak = CGFloat(max(plot.peak, 1))
        let current = plot.currentIndex
        return ZStack(alignment: .bottomLeading) {
            ForEach(plot.measured) { point in
                let index = plot.index(of: point.date) ?? 0
                RoundedRectangle(cornerRadius: 2)
                    .fill(index == current ? RoundtripPalette.chartBar : RoundtripPalette.chartBarMuted)
                    .frame(width: max(step - 2, 1), height: plotHeight * CGFloat(point.summary.totalBytes) / peak)
                    .offset(x: CGFloat(index) * step + 1)
            }
        }
        .fixedSize()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }

    private var axis: some View {
        GeometryReader { proxy in
            let step = max(1, proxy.size.width / CGFloat(max(points.count, 1)))
            let stride = max(1, Int(ceil(58 * textSize.scale / step)))
            let spacing = granularity == .hourly ? ([3, 4, 6, 12, 24].first { $0 >= stride } ?? 24) : stride
            ZStack(alignment: .leading) {
                ForEach(points.indices, id: \.self) { index in
                    let date = points[index].date
                    let tick = granularity == .hourly ? Calendar.current.component(.hour, from: date) : index
                    if tick % spacing == 0 {
                        Text(tickLabel(date))
                            .roundtripFont(.caption)
                            .foregroundStyle(RoundtripPalette.textSecondary)
                            .fixedSize()
                            .frame(width: 56 * textSize.scale, alignment: index == 0 ? .leading : .center)
                            .offset(x: index == 0 ? 0 : min(proxy.size.width - 56 * textSize.scale,
                                                           (CGFloat(index) + 0.5) * step - 28 * textSize.scale))
                    }
                }
            }
        }
        .frame(height: 16 * textSize.scale)
        .accessibilityHidden(true)
    }

    private func tickLabel(_ date: Date) -> String {
        if granularity == .hourly { return date.formatted(.dateTime.hour()) }
        if points.count <= 7 { return date.formatted(.dateTime.weekday(.abbreviated)) }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    private func readout(_ plot: UsagePlot, point: UsageChartPoint) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                if selectedDate == point.date { Image(systemName: "pin.fill") }
                Text(plot.intervalLabel(point)).fontWeight(.semibold)
            }
            if compact && point.hasMeasurement {
                Text(plot.reading(point, compact: true))
                HStack(spacing: 10) {
                    Label(UsagePlot.bytes(point.summary.downloadedBytes), systemImage: "arrow.down")
                    Label(UsagePlot.bytes(point.summary.uploadedBytes), systemImage: "arrow.up")
                }
            } else if filter != .both || !point.hasMeasurement {
                Text(plot.reading(point, compact: compact))
            } else {
                value("Total", point.summary.totalBytes)
                value("Download", point.summary.downloadedBytes)
                value("Upload", point.summary.uploadedBytes)
            }
        }
        .roundtripFont(.caption)
        .monospacedDigit()
        .padding(.horizontal, 9)
        .padding(.vertical, compact ? 3 : 6)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9))
        .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func value(_ title: String, _ bytes: UInt64) -> some View {
        HStack {
            Text(title).foregroundStyle(RoundtripPalette.textSecondary)
            Text(UsagePlot.bytes(bytes)).fontWeight(.medium)
        }
    }
}

private struct PlotShape: Hashable {
    let granularity: UsageChartGranularity
    let slots: Int
}

private struct DashboardBars: View {
    let plot: UsagePlot
    let patterns: Bool
    let step: CGFloat

    var body: some View {
        let peak = Double(max(1, plot.peak))
        // Keep every x position stable for interpolation. Missing and future slots
        // have no height and remain excluded from measured and accessible values.
        Chart(plot.points.indices, id: \.self) { index in
            let point = plot.points[index]
            let visible = point.hasMeasurement && point.date <= plot.now
            let slot = Double(index) + 0.5
            if plot.filter != .download {
                BarMark(
                    x: .value("Interval", slot),
                    y: .value("Upload", visible ? Double(point.summary.uploadedBytes) : 0),
                    width: .fixed(step * 0.8)
                )
                .foregroundStyle(RoundtripPalette.green)
                .annotation(position: .overlay, spacing: 0) {
                    if patterns { Hatching() }
                }
            }
            if plot.filter != .upload {
                BarMark(
                    x: .value("Interval", slot),
                    y: .value("Download", visible ? Double(point.summary.downloadedBytes) : 0),
                    width: .fixed(step * 0.8)
                )
                .foregroundStyle(RoundtripPalette.chartBarMuted)
            }
        }
        .chartXScale(domain: 0...Double(max(1, plot.points.count)), range: .plotDimension(padding: 0))
        .chartYScale(domain: 0...peak, range: .plotDimension(padding: 0))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .allowsHitTesting(false)
    }
}

private struct Hatching: View {
    var body: some View {
        Canvas { context, size in
            var lines = Path()
            for x in stride(from: -size.height, to: size.width, by: 5) {
                lines.move(to: CGPoint(x: x, y: size.height))
                lines.addLine(to: CGPoint(x: x + size.height, y: 0))
            }
            context.stroke(lines, with: .color(.black.opacity(0.5)), lineWidth: 1)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

private extension View {
    @ViewBuilder
    func plotReturn(focused: Bool, action: @escaping () -> Void) -> some View {
        if #available(macOS 14, *) {
            onKeyPress(.return) {
                action()
                return .handled
            }
        } else {
            background {
                if focused {
                    Button("Pin interval", action: action)
                        .keyboardShortcut(.return, modifiers: [])
                        .focusable(false)
                        .opacity(0)
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

struct UsageGraph: AXChartDescriptorRepresentable {
    let plot: UsagePlot

    func makeChartDescriptor() -> AXChartDescriptor {
        let x = AXCategoricalDataAxisDescriptor(title: "Interval", categoryOrder: plot.elapsed.map(plot.intervalLabel))
        let y = AXNumericDataAxisDescriptor(title: "Usage", range: 0...Double(max(1, plot.peak)), gridlinePositions: []) {
            UsagePlot.bytes(UInt64(min(max($0, 0), Double(Int64.max))))
        }
        let samples = plot.measured.map { point in
            AXDataPoint(x: plot.intervalLabel(point), y: Double(plot.filter.bytes(point)), label: plot.reading(point))
        }
        let title = plot.filter == .both ? "Total usage" : plot.filter.rawValue
        let series = AXDataSeriesDescriptor(name: title, isContinuous: false, dataPoints: samples)
        return AXChartDescriptor(title: title, summary: plot.summary, xAxis: x, yAxis: y, series: [series])
    }

    func updateChartDescriptor(_ descriptor: AXChartDescriptor) {
        let updated = makeChartDescriptor()
        descriptor.title = updated.title
        descriptor.summary = updated.summary
        descriptor.xAxis = updated.xAxis
        descriptor.yAxis = updated.yAxis
        descriptor.series = updated.series
    }
}
