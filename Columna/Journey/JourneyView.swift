//
//  JourneyView.swift
//  Columna
//
//  Visual target: Docs/references/journey-vibe-ref.jpeg (Jacob’s original Duo
//  Math screenshot; MD5 124449bf50466ec31645cf303a5d17cc). Columna
//  parchment/bronze, not Duo pink. Today is the frontier; no future nodes.
//  Completed days stay on the lit accent path.
//

import SwiftUI

struct JourneyView: View {
    @State private var presentedLink: CatechismLink?
    @State private var showingSettings = false
    @AppStorage(JourneyProgress.startDateKey) private var startTimestamp: Double = 0

    private var currentDayNumber: Int {
        let start = startTimestamp == 0
            ? Date.now
            : Date(timeIntervalSince1970: startTimestamp)
        return JourneyProgress.currentDayNumber(
            startDate: start,
            totalDays: CatechismCatalog.days.count
        )
    }

    private var chronologicalDays: [JourneyDay] {
        JourneyDay.visiblePath(currentDay: currentDayNumber)
    }

    /// Today is first (top of the scroll). Older days trail downward. No future nodes.
    private var pathDays: [JourneyDay] {
        Array(chronologicalDays.reversed())
    }

    private var today: JourneyDay? {
        chronologicalDays.last
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 36)

                    JourneyWindingPath(days: pathDays) { day in
                        presentedLink = CatechismLink(url: CatechismSource.url(forDay: day.number))
                    }
                    .padding(.bottom, 80)
                }
            }
            .scrollIndicators(.hidden)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(ColumnaPalette.parchment, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        .sheet(item: $presentedLink) { link in
            SafariView(url: link.url)
                .ignoresSafeArea()
        }
        .onAppear {
            if startTimestamp == 0 {
                JourneyProgress.markJourneyStartedIfNeeded()
                startTimestamp = JourneyProgress.startDate().timeIntervalSince1970
            }
        }
    }

    /// Duo-style unit banner — the rounded hill at the top of the path.
    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            Capsule()
                .fill(ColumnaPalette.ink.opacity(0.18))
                .frame(width: 2, height: 36)

            VStack(alignment: .leading, spacing: 3) {
                Text((today?.part ?? "Journey").uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(1.6)
                    .foregroundStyle(ColumnaPalette.inkMuted)
                Text(today.map { "Today · \($0.sectionRangeLabel)" } ?? "Journey")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(
            Capsule(style: .continuous)
                .fill(ColumnaPalette.journeyHeader)
        )
        .shadow(color: ColumnaPalette.bronze.opacity(0.22), radius: 14, y: 5)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(headerAccessibility)
    }

    private var headerAccessibility: String {
        guard let today else { return "Journey" }
        return "\(today.part). Today, \(today.sectionRangeLabel), \(today.title)."
    }
}

private struct JourneyWindingPath: View {
    let days: [JourneyDay]
    let action: (JourneyDay) -> Void

    /// Duo Math packs nodes tightly; keep this airier.
    private let spacing: CGFloat = 156
    private let amplitude: CGFloat = 96

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let positions = days.indices.map { index -> CGPoint in
                let y = CGFloat(index) * spacing + 56
                let wave = sin(CGFloat(index) * 0.78 + 0.35)
                let x = width / 2 + wave * amplitude
                return CGPoint(x: x, y: y)
            }

            ZStack {
                QuietPathDecor(width: width, height: pathHeight)

                pathStroke(through: positions)
                    .stroke(
                        ColumnaPalette.path,
                        style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                    )

                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    let point = positions[index]
                    JourneyDayNode(day: day) {
                        action(day)
                    }
                    .position(point)

                    if index < days.count - 1 {
                        tinyStars(around: midpoint(positions[index], positions[index + 1]), index: index)
                    }
                }
            }
        }
        .frame(height: pathHeight)
        .frame(maxWidth: .infinity)
    }

    private var pathHeight: CGFloat {
        max(CGFloat(max(days.count - 1, 0)) * spacing + 160, 280)
    }

    private func pathStroke(through points: [CGPoint]) -> Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: first)
            for index in 1..<points.count {
                let previous = points[index - 1]
                let current = points[index]
                let mid = midpoint(previous, current)
                let sway: CGFloat = index.isMultiple(of: 2) ? 40 : -40
                path.addQuadCurve(
                    to: current,
                    control: CGPoint(x: mid.x + sway, y: mid.y)
                )
            }
        }
    }

    private func midpoint(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
        CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    }

    private func tinyStars(around point: CGPoint, index: Int) -> some View {
        ZStack {
            if index.isMultiple(of: 2) {
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { _ in
                        Image(systemName: "star.fill")
                            .font(.system(size: 8, weight: .bold))
                    }
                }
                .foregroundStyle(ColumnaPalette.bronze.opacity(0.45))
                .offset(y: 18)
            }
        }
        .position(point)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct JourneyDayNode: View {
    let day: JourneyDay
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                ZStack {
                    if day.isCurrent {
                        Circle()
                            .stroke(ColumnaPalette.bronze.opacity(0.4), lineWidth: 3)
                            .frame(width: 122, height: 122)
                        Circle()
                            .stroke(ColumnaPalette.bronze, lineWidth: 5)
                            .frame(width: 106, height: 106)
                    }

                    Circle()
                        .fill(fill)
                        .frame(width: day.isCurrent ? 88 : 80, height: day.isCurrent ? 88 : 80)
                        .shadow(
                            color: day.isCurrent ? ColumnaPalette.bronze.opacity(0.5) : ColumnaPalette.bronze.opacity(0.22),
                            radius: day.isCurrent ? 14 : 6,
                            y: 5
                        )

                    Image(systemName: "star.fill")
                        .font(.system(size: day.isCurrent ? 32 : 26, weight: .bold))
                        .foregroundStyle(glyphColor)
                }

                Text(day.isCurrent ? "Today" : "Day \(day.number)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(day.isCurrent ? ColumnaPalette.ink : ColumnaPalette.inkMuted)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility)
    }

    private var fill: Color {
        if day.isCurrent { return ColumnaPalette.bronze }
        return Color.white.opacity(0.92)
    }

    private var glyphColor: Color {
        if day.isCurrent { return ColumnaPalette.parchment }
        return ColumnaPalette.bronzeDeep
    }

    private var accessibility: String {
        let status = day.isCurrent ? "today" : "completed"
        return "Day \(day.number), \(status), \(day.sectionRangeLabel), \(day.title). Opens Catechism in Safari."
    }
}

/// Sparse grey figures + a chest — quiet, not a product mascot.
private struct QuietPathDecor: View {
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack {
            QuietSeatedFigure()
                .frame(width: 140, height: 150)
                .position(x: width * 0.78, y: min(210, height * 0.28))

            QuietChest()
                .frame(width: 72, height: 56)
                .position(x: width * 0.58, y: min(height * 0.62, height - 80))

            QuietWavingFigure()
                .frame(width: 130, height: 140)
                .position(x: width * 0.22, y: min(height * 0.78, height - 70))
        }
        .foregroundStyle(ColumnaPalette.stone)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct QuietSeatedFigure: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(ColumnaPalette.stone.opacity(0.55))
                .frame(width: 108, height: 88)
                .rotationEffect(.degrees(-18))
                .offset(x: 10, y: 18)
            VStack(spacing: 4) {
                Circle()
                    .fill(ColumnaPalette.column.opacity(0.35))
                    .frame(width: 36, height: 36)
                Capsule()
                    .fill(ColumnaPalette.column.opacity(0.28))
                    .frame(width: 44, height: 38)
            }
            .offset(y: -6)
        }
    }
}

private struct QuietWavingFigure: View {
    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(spacing: 3) {
                Circle()
                    .fill(ColumnaPalette.column.opacity(0.35))
                    .frame(width: 32, height: 32)
                Capsule()
                    .fill(ColumnaPalette.column.opacity(0.28))
                    .frame(width: 40, height: 36)
            }
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(ColumnaPalette.stone.opacity(0.5))
                .frame(width: 36, height: 32)
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(ColumnaPalette.stone.opacity(0.4))
                .frame(width: 28, height: 24)
        }
    }
}

private struct QuietChest: View {
    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(ColumnaPalette.stone.opacity(0.55))
                .frame(height: 16)
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(ColumnaPalette.column.opacity(0.28))
                .frame(height: 28)
                .overlay {
                    Circle()
                        .fill(ColumnaPalette.bronze.opacity(0.45))
                        .frame(width: 10, height: 10)
                }
        }
    }
}

#Preview {
    JourneyView()
}
