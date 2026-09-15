//
//  ContentView.swift
//  Columna
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            JourneyView()
                .tabItem {
                    Label("Journey", systemImage: "map")
                }

            PillarsView()
                .tabItem {
                    Label("Pillars", systemImage: "building.columns")
                }
        }
        .tint(ColumnaPalette.bronze)
    }
}

#Preview {
    ContentView()
}
