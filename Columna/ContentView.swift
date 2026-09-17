//
//  ContentView.swift
//  Columna
//

import SwiftData
import SwiftUI

private enum AppTab: Hashable {
    case journey
    case pillars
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

            PillarsView()
                .tabItem {
                    Label("Pillars", systemImage: "building.columns")
                }
                .tag(AppTab.pillars)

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
