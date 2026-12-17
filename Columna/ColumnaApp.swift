import SwiftData
import SwiftUI
import UserNotifications

@main
struct ColumnaApp: App {
    @AppStorage(JourneyProgress.onboardingKey) private var hasSeenOnboarding = false
    @AppStorage(AppearancePreference.darkModeKey) private var isDarkMode = false

    init() {
        JourneyProgress.prepareStoredProgress()
        UNUserNotificationCenter.current().delegate = NotificationRouter.shared
        WidgetSync.sync()
    }

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([Reflection.self, ReaderPreferences.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            AppRootView(hasSeenOnboarding: $hasSeenOnboarding)
                .propagateVerticalBarEnvironment()
                .appearancePreference(isDarkMode: isDarkMode)
                .modifier(ReaderPreferencesBootstrap())
                .task(id: hasSeenOnboarding) {
                    WidgetSync.sync()
                    guard hasSeenOnboarding else { return }
                    await DailyReadingNotification.syncOnLaunch()
                }
                .onOpenURL { url in
                    guard ReadingLaunch.requestsStart(url: url) else { return }
                    PendingReadingLaunch.shared.request()
                }
        }
        .modelContainer(sharedModelContainer)
    }
}

private struct AppRootView: View {
    @Binding var hasSeenOnboarding: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var showMainApp: Bool
    @State private var veilOpacity = 0.0
    @State private var isFadingIntoApp = false

    init(hasSeenOnboarding: Binding<Bool>) {
        _hasSeenOnboarding = hasSeenOnboarding
        _showMainApp = State(initialValue: hasSeenOnboarding.wrappedValue)
    }

    var body: some View {
        ZStack {
            // Always paint parchment edge-to-edge so iPhone Duo's vertical bar
            // column never falls through to the system white window fill.
            ColumnaPalette.parchment
                .ignoresSafeArea()

            if showMainApp {
                ContentView()
            } else {
                OnboardingView(hasSeenOnboarding: $hasSeenOnboarding)
            }

            ColumnaPalette.parchment
                .ignoresSafeArea()
                .opacity(veilOpacity)
                .allowsHitTesting(veilOpacity > 0.05)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active || phase == .background {
                WidgetSync.sync()
            }
            guard phase == .active, hasSeenOnboarding else { return }
            Task { await DailyReadingNotification.schedule() }
        }
        .onChange(of: hasSeenOnboarding) { _, seen in
            if seen {
                Task { await fadeIntoApp() }
            } else {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    showMainApp = false
                    veilOpacity = 0
                    isFadingIntoApp = false
                }
            }
        }
    }

    @MainActor
    private func fadeIntoApp() async {
        guard !showMainApp, !isFadingIntoApp else { return }
        isFadingIntoApp = true

        if reduceMotion {
            revealMainApp()
            isFadingIntoApp = false
            return
        }

        withAnimation(.easeInOut(duration: 0.38)) {
            veilOpacity = 1
        }
        try? await Task.sleep(for: .milliseconds(400))
        revealMainApp()
        try? await Task.sleep(for: .milliseconds(120))
        withAnimation(.easeInOut(duration: 0.55)) {
            veilOpacity = 0
        }
        isFadingIntoApp = false
    }

    private func revealMainApp() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            showMainApp = true
        }
    }
}

private struct ReaderPreferencesBootstrap: ViewModifier {
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content.onAppear {
            _ = ReaderPreferencesStore.current(in: modelContext)
        }
    }
}
