import Foundation

@MainActor
final class MainNavigation: ObservableObject {
    @Published var route: DashboardSection = .overview
    @Published private(set) var sidebarSelection: DashboardSection = .overview

    func show(_ route: DashboardSection) {
        sidebarSelection = route
        self.route = route
    }

    func openDetail(from source: DashboardSection) {
        sidebarSelection = source
        route = .detail
    }

    func back() {
        route = sidebarSelection
    }
}
