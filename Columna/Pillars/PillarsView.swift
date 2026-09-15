//
//  PillarsView.swift
//  Columna
//
//  Secondary surface: four CCC parts as floating columns.
//  Not the main progress spine in v1.
//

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
                                presentedLink = CatechismLink(url: CatechismSource.url(for: part))
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Pillars")
            .navigationBarTitleDisplayMode(.large)
        }
        .sheet(item: $presentedLink) { link in
            SafariView(url: link.url)
                .ignoresSafeArea()
        }
    }
}

private struct PillarCard: View {
    let part: CatechismPart
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 16) {
                PillarArt()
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
            .frame(maxWidth: .infinity, minHeight: 236)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color.white.opacity(0.78))
                    .shadow(color: part.tint.opacity(0.18), radius: 16, y: 8)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(part.title), \(part.subtitle). Opens Catechism in Safari.")
    }
}

/// Jacob's Ionic column art (original rendering, not a template tint).
private struct PillarArt: View {
    var body: some View {
        Image("PillarIonic")
            .renderingMode(.original)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(height: 118)
            .accessibilityHidden(true)
    }
}

#Preview {
    PillarsView()
}
