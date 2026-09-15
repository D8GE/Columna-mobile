//
//  ColumnaApp.swift
//  Columna
//

import SwiftUI

@main
struct ColumnaApp: App {
    @AppStorage(JourneyProgress.onboardingKey) private var hasSeenOnboarding = false

    var body: some Scene {
        WindowGroup {
            if hasSeenOnboarding {
                ContentView()
            } else {
                OnboardingView(hasSeenOnboarding: $hasSeenOnboarding)
            }
        }
    }
}
