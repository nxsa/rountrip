import SwiftUI

struct ContentView: View {
    @ObservedObject var state: AppState
    @ObservedObject var navigation: MainNavigation
    let onSettings: () -> Void

    @State private var searchText = ""
    @State private var networkSelection: String?

    // Commands and the system Back button share one navigation state.
    private var detailPath: Binding<[DashboardSection]> {
        Binding(
            get: { navigation.route == .detail ? [.detail] : [] },
            set: { path in
                if path.isEmpty, navigation.route == .detail {
                    navigation.back(animated: !RoundtripMotion.keyboardEvent)
                }
            }
        )
    }

    var body: some View {
        NavigationSplitView {
            DashboardSidebar(navigation: navigation, onSettings: onSettings)
                .navigationSplitViewColumnWidth(min: 155, ideal: 190, max: 280)
        } detail: {
            NavigationStack(path: detailPath) {
                destination
                    .modifier(DashboardEntrance(navigation: navigation, detail: false))
                    .navigationDestination(for: DashboardSection.self) { _ in
                        NetworkDetailView(state: state)
                            .modifier(DashboardEntrance(navigation: navigation, detail: true))
                    }
            }
            .frame(minWidth: 600)
        }
        .frame(minWidth: 820, minHeight: 500)
        .onAppear { state.refresh() }
        .onChange(of: state.status.selectedNetwork?.id) { networkID in
            if networkID == nil, navigation.route == .detail { navigation.back() }
        }
    }

    @ViewBuilder
    private var destination: some View {
        if navigation.sidebarSelection == .networks {
            NetworksListView(state: state, searchText: $searchText, selection: $networkSelection, isActive: navigation.route == .networks) { connection in
                state.selectNetwork(connection, filter: state.status.networkFilter)
                navigation.openDetail(animated: !RoundtripMotion.keyboardEvent)
            }
            .dashboardTitle("Networks")
        } else {
            OverviewView(state: state, navigation: navigation) {
                searchText = ""
                networkSelection = nil
                state.selectNetworkRange(state.status.selectedPeriod)
                navigation.show(.networks)
            }
        }
    }
}

// Keep the native stack, Back action and focus restoration. Only the incoming
// content moves, so outgoing controls cannot remain interactive over the new page.
private struct DashboardEntrance: ViewModifier {
    let navigation: MainNavigation
    let detail: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.layoutDirection) private var direction
    @State private var appeared = false

    func body(content: Content) -> some View {
        let active = detail == (navigation.route == .detail)
        let entering = active && !appeared && !reduced && navigation.animatesDetailChange
        let fromTrailing = detail == (direction == .leftToRight)
        grouped(content)
            .offset(x: entering ? (fromTrailing ? 10 : -10) : 0)
            .opacity(entering ? 0.65 : 1)
            .onAppear {
                withAnimation(entering ? RoundtripMotion.navigation : nil) { appeared = true }
            }
            .onDisappear { appeared = false }
    }

    @ViewBuilder
    private func grouped(_ content: Content) -> some View {
        if #available(macOS 14, *) {
            content.geometryGroup()
        } else {
            content
        }
    }
}

extension View {
    func dashboardTitle(_ title: String, subtitle: String? = nil) -> some View {
        navigationTitle(title)
            .navigationSubtitle(subtitle ?? "")
    }
}

#if DEBUG
#Preview("Main Window") {
    ContentView(state: .makePreview(), navigation: MainNavigation(), onSettings: {})
}
#endif
