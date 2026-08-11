import SwiftUI

struct ContentView: View {
    @ObservedObject var state: AppState

    var body: some View {
        OverviewView(state: state)
    }
}
