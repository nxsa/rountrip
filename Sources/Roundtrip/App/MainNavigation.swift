import Foundation

@MainActor
final class MainNavigation: ObservableObject {
    @Published var route: DashboardSection = .overview
    @Published private(set) var sidebarSelection: DashboardSection = .overview

    private(set) var animatesDetailChange = false

    func show(_ route: DashboardSection) {
        animatesDetailChange = false
        sidebarSelection = route
        self.route = route
    }

    func openDetail(animated: Bool = false) {
        animatesDetailChange = animated
        route = .detail
    }

    func back(animated: Bool = false) {
        animatesDetailChange = animated && route == .detail
        route = sidebarSelection
    }
}
