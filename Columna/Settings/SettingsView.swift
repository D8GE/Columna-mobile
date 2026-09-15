//
//  SettingsView.swift
//  Columna
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(JourneyProgress.onboardingKey) private var hasSeenOnboarding = true

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Replay introduction") {
                        hasSeenOnboarding = false
                    }
                    Button("Restart journey", role: .destructive) {
                        JourneyProgress.resetStartDate()
                    }
                }

                Section("Catechism") {
                    Link("Official Holy See text", destination: CatechismSource.defaultPage)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(ColumnaPalette.bronze)
    }
}

#Preview {
    SettingsView()
}
