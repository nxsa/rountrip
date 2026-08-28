import SwiftUI

struct ContentView: View {
    @AppStorage("appearance") private var appearance = "system"
    @ObservedObject var state: AppState
    @ObservedObject var navigation: MainNavigation

    var body: some View {
        OverviewView(state: state, navigation: navigation)
            .preferredColorScheme(colorScheme)
    }

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}
