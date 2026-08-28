import SwiftUI

struct ContentView: View {
    @ObservedObject var state: AppState
    @ObservedObject var navigation: MainNavigation

    var body: some View {
        OverviewView(state: state, navigation: navigation)
    }
}
