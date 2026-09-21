//
//  PillarsView.swift
//  Columna
//
//  Secondary surface: four CCC parts as floating columns.
//  Not the main progress spine in v1.
//

import SwiftData
import SwiftUI

struct PillarsView: View {
    @State private var presentedLink: CatechismLink?

    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Read by theme. The journey path is still the daily habit.")
                        .font(.subheadline)
                        .foregroundStyle(ColumnaPalette.inkMuted)
                        .padding(.horizontal, 4)

                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(CatechismPart.allCases) { part in
                            PillarCard(part: part) {
                                presentedLink = CatechismLink(
                                    url: CatechismSource.url(for: part),
                                    title: part.title
                                )
                            }
                        }
                    }
                }
                .padding(20)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Pillars")
            .navigationBarTitleDisplayMode(.large)
        }
        .fullScreenCover(item: $presentedLink) { link in
            CatechismReaderView(
                url: link.url,
                readingTitle: link.title,
                dayNumber: link.dayNumber,
                sitting: link.sitting
            )
                .presentationBackground(ColumnaPalette.parchment)
        }
    }
}

private struct PillarCard: View {
    let part: CatechismPart
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 16) {
                PillarGlyph(tint: part.tint)
                Image(systemName: part.symbolName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(part.tint)
                VStack(spacing: 6) {
                    Text(part.title)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ColumnaPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(part.subtitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(part.tint)
                }
            }
            .padding(.vertical, 22)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 220)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(ColumnaPalette.surface)
                    .shadow(color: ColumnaPalette.ink.opacity(0.08), radius: 8, y: 3)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(part.title), \(part.subtitle). Opens Catechism reader.")
    }
}

/// Simple column silhouette — a placeholder Jacob can replace later.
private struct PillarGlyph: View {
    let tint: Color

    var body: some View {
        VStack(spacing: 3) {
            Capsule()
                .fill(tint.opacity(0.95))
                .frame(width: 42, height: 8)
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(tint)
                .frame(width: 26, height: 72)
            Capsule()
                .fill(tint.opacity(0.85))
                .frame(width: 48, height: 10)
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    PillarsView()
        .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
