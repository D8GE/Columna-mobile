//
//  JourneyView.swift
//  Columna
//

import SwiftUI

struct JourneyView: View {
    private let days = JourneyDay.placeholders
    @State private var presentedLink: CatechismLink?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    path
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationTitle("Journey")
            .navigationBarTitleDisplayMode(.large)
        }
        .sheet(item: $presentedLink) { link in
            SafariView(url: link.url)
                .ignoresSafeArea()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("About five minutes a day.")
                .font(.title3.weight(.semibold))
                .foregroundStyle(ColumnaPalette.ink)
            Text("Follow the path through the Catechism. Each day opens the official text on the Vatican site.")
                .font(.subheadline)
                .foregroundStyle(ColumnaPalette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                stubChip(systemImage: "flame.fill", text: "Streak soon")
                stubChip(systemImage: "clock", text: "Day \(days.first(where: { $0.isCurrent })?.number ?? 1)")
            }
            .padding(.top, 4)
        }
        .padding(.top, 8)
    }

    private func stubChip(systemImage: String, text: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(ColumnaPalette.parchmentDeep, in: Capsule())
            .foregroundStyle(ColumnaPalette.column)
    }

    private var path: some View {
        VStack(spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                JourneyDayNode(
                    day: day,
                    leansLeading: index.isMultiple(of: 2),
                    showsConnector: index < days.count - 1
                ) {
                    presentedLink = CatechismLink(url: CatechismSource.url(forDay: day.number))
                }
            }
        }
        .padding(.vertical, 8)
    }
}

private struct JourneyDayNode: View {
    let day: JourneyDay
    let leansLeading: Bool
    let showsConnector: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if !leansLeading { Spacer(minLength: 48) }
                nodeButton
                if leansLeading { Spacer(minLength: 48) }
            }
            if showsConnector {
                Capsule()
                    .fill(ColumnaPalette.path)
                    .frame(width: 4, height: 36)
                    .offset(x: leansLeading ? -36 : 36)
                    .padding(.vertical, 2)
            }
        }
    }

    private var nodeButton: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(fill)
                        .frame(width: 56, height: 56)
                        .shadow(color: ColumnaPalette.column.opacity(day.isCurrent ? 0.28 : 0.12), radius: day.isCurrent ? 10 : 4, y: 3)
                    if day.isCompleted {
                        Image(systemName: "checkmark")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                    } else {
                        Text("\(day.number)")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(day.isCurrent ? .white : ColumnaPalette.ink)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Day \(day.number)")
                        .font(.headline)
                        .foregroundStyle(ColumnaPalette.ink)
                    Text(statusLine)
                        .font(.caption)
                        .foregroundStyle(ColumnaPalette.inkMuted)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.inkMuted)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(0.72))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(day.isCurrent ? ColumnaPalette.column.opacity(0.35) : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Day \(day.number), \(statusLine). Opens Catechism in Safari.")
    }

    private var fill: Color {
        if day.isCompleted { return ColumnaPalette.completed }
        if day.isCurrent { return ColumnaPalette.column }
        return ColumnaPalette.stone
    }

    private var statusLine: String {
        if day.isCompleted, let minutes = day.minutesRead {
            return "\(day.sectionRangeLabel) · \(minutes) min"
        }
        if day.isCurrent {
            return "\(day.sectionRangeLabel) · today"
        }
        return day.sectionRangeLabel
    }
}

#Preview {
    JourneyView()
}
