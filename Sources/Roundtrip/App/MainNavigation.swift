import Foundation

@MainActor
final class MainNavigation: ObservableObject {
    @Published var route: DashboardSection = .overview
    @Published private(set) var previousRoute: DashboardSection = .overview

    func show(_ route: DashboardSection) {
        if self.route != .detail {
            previousRoute = self.route
        }
        self.route = route
    }

    func openDetail(from source: DashboardSection) {
        previousRoute = source
        route = .detail
    }

    func back() {
        route = previousRoute
    }
}
