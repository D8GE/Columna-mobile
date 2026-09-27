//
//  OnboardingZoomStep.swift
//  Columna
//
//  Live vatican.va preview so the reader can set page zoom before the
//  first sitting. The same preference drives the in-app reader.
//

import SwiftData
import SwiftUI

struct OnboardingZoomStep: View {
    let onContinue: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query private var preferences: [ReaderPreferences]
    @State private var pageLoad: CatechismPageLoad = .loading

    private var url: URL { CatechismSource.url(forDay: 1) }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                Text("Make the words easy to read.")
                    .font(.title.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .multilineTextAlignment(.center)
                Text("This is the Holy See's own page. Drag until the type feels comfortable — you can change it later in Settings.")
                    .font(.body)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
            .padding(.top, 8)
            .padding(.bottom, 14)

            preview
                .padding(.horizontal, 16)

            VStack(spacing: 10) {
                ReadingSizeControl(zoom: sizeBinding, playsTapSound: true)
                Text(sizeCaption)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .animation(.snappy(duration: 0.2), value: sizeCaption)
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)

            Button("Looks good") {
                ColumnaSound.tap.play()
                onContinue()
            }
                .buttonStyle(ColumnaPrimaryButtonStyle.onboarding)
                .padding(.horizontal, 24)
                .padding(.top, 14)
                .padding(.bottom, 24)
        }
        .onAppear {
            _ = ReaderPreferencesStore.current(in: modelContext)
        }
    }

    private var preview: some View {
        ZStack {
            CatechismWebView(url: url, pageLoad: $pageLoad)

            if pageLoad == .loading {
                VStack(spacing: 10) {
                    ProgressView()
                        .tint(ColumnaPalette.bronzeDeep)
                        .controlSize(.large)
                    Text("Opening the Holy See's page…")
                        .font(.footnote)
                        .foregroundStyle(ColumnaPalette.inkMuted)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: pageLoad)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ColumnaPalette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(ColumnaPalette.stone.opacity(0.7), lineWidth: 1.5)
        )
        .shadow(color: ColumnaPalette.ink.opacity(0.08), radius: 16, y: 6)
        .accessibilityLabel("Catechism preview from vatican.va. Adjust reading size below.")
    }

    private var sizeBinding: Binding<Double> {
        ReaderPreferencesStore.sizeBinding(in: modelContext, preferences: preferences)
    }

    private var sizeCaption: String {
        switch sizeBinding.wrappedValue {
        case ..<0.25:
            "Standard"
        case ..<0.55:
            "Comfortable"
        case ..<0.8:
            "Large"
        default:
            "Extra large"
        }
    }
}

#Preview {
    OnboardingZoomStep(onContinue: {})
        .background(ColumnaPalette.parchment)
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
