import SwiftData
import SwiftUI

private enum AppTab: Hashable {
    case journey
    case reflections
}

struct ContentView: View {
    @State private var selectedTab: AppTab = .journey
    @State private var readingLaunchID: Int
    @State private var forwardedLaunchID: Int
    @ObservedObject private var readingLaunches = PendingReadingLaunch.shared

    init() {
        let generation = PendingReadingLaunch.shared.generation
        _readingLaunchID = State(initialValue: generation)
        _forwardedLaunchID = State(initialValue: generation)
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            JourneyView(readingLaunchID: readingLaunchID)
                .tabItem {
                    Label("Journey", systemImage: "map")
                }
                .tag(AppTab.journey)
                .columnaBarChrome()

            ReflectionsView()
                .tabItem {
                    Label("Reflections", systemImage: "note.text")
                }
                .tag(AppTab.reflections)
                .columnaBarChrome()
        }
        // Extend parchment under Duo’s vertical bar (asymmetric safe area).
        .background(ColumnaPalette.parchment.ignoresSafeArea())
        .tint(ColumnaPalette.bronze)
        .sensoryFeedback(.selection, trigger: selectedTab)
        .onAppear(perform: forwardReadingLaunch)
        .onChange(of: readingLaunches.generation) { _, _ in
            forwardReadingLaunch()
        }
    }

    private func forwardReadingLaunch() {
        let generation = readingLaunches.generation
        guard generation != forwardedLaunchID else { return }
        forwardedLaunchID = generation
        selectedTab = .journey
        readingLaunchID = generation
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
