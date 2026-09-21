//
//  ContentView.swift
//  Columna
//

import SwiftData
import SwiftUI

private enum AppTab: Hashable {
    case journey
    case reflections
}

struct ContentView: View {
    @State private var selectedTab: AppTab = .journey

    var body: some View {
        TabView(selection: $selectedTab) {
            JourneyView()
                .tabItem {
                    Label("Journey", systemImage: "map")
                }
                .tag(AppTab.journey)

            ReflectionsView()
                .tabItem {
                    Label("Reflections", systemImage: "note.text")
                }
                .tag(AppTab.reflections)
        }
        .tint(ColumnaPalette.bronze)
        .sensoryFeedback(.selection, trigger: selectedTab)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
