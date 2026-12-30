import SwiftUI

enum DashboardSection: String, CaseIterable, Hashable {
    case overview
    case networks
    case detail
}

struct DashboardSidebar: View {
    @ObservedObject var navigation: MainNavigation
    let onSettings: () -> Void

    private var selection: Binding<DashboardSection?> {
        Binding(
            get: { navigation.sidebarSelection },
            set: { section in
                if let section { navigation.show(section) }
            }
        )
    }

    var body: some View {
        List(selection: selection) {
            Label("Overview", systemImage: "gauge")
                .tag(DashboardSection.overview)
                .help("Overview")
            Label("Networks", systemImage: "network")
                .tag(DashboardSection.networks)
                .help("Networks")
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, alignment: .leading) {
            Button(action: onSettings) {
                Label("Settings", systemImage: "gearshape")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(FeedbackButtonStyle())
            .help("Settings")
            .padding(8)
        }
        .roundtripFont(.subheadline)
    }
}
