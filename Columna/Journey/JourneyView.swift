//
//  JourneyView.swift
//  Columna
//

import SwiftUI

struct JourneyView: View {
    @State private var presentedLink: CatechismLink?

    private var currentDayNumber: Int {
        JourneyProgress.currentDayNumber(
            startDate: JourneyProgress.startDate(),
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
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 28)

                    JourneyWindingPath(days: pathDays) { day in
                        presentedLink = CatechismLink(url: CatechismSource.url(forDay: day.number))
                    }
                    .padding(.bottom, 56)
                }
            }
            .scrollIndicators(.hidden)
            .background {
                JourneyBackdrop()
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(item: $presentedLink) { link in
            SafariView(url: link.url)
                .ignoresSafeArea()
        }
        .onAppear {
            JourneyProgress.markJourneyStartedIfNeeded()
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text((today?.part ?? "Journey").uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(ColumnaPalette.ink.opacity(0.55))
                Text(today.map { "Today · \($0.sectionRangeLabel)" } ?? "Journey")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(ColumnaPalette.journeyHeader)
        )
        .shadow(color: ColumnaPalette.bronze.opacity(0.28), radius: 16, y: 6)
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

    /// Airier than the Duo reference so the path can breathe.
    private let spacing: CGFloat = 118
    private let amplitude: CGFloat = 92

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let positions = days.indices.map { index -> CGPoint in
                let y = CGFloat(index) * spacing + 48
                let wave = sin(CGFloat(index) * 0.82 + 0.4)
                let x = width / 2 + wave * amplitude
                return CGPoint(x: x, y: y)
            }

            ZStack {
                pathStroke(through: positions)
                    .stroke(
                        ColumnaPalette.journeyPath,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round)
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
        max(CGFloat(days.count - 1) * spacing + 120, 180)
    }

    private func pathStroke(through points: [CGPoint]) -> Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: first)
            for index in 1..<points.count {
                let previous = points[index - 1]
                let current = points[index]
                let mid = midpoint(previous, current)
                let sway: CGFloat = index.isMultiple(of: 2) ? 36 : -36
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
        let count = index.isMultiple(of: 3) ? 2 : 0
        return ZStack {
            if count > 0 {
                Image(systemName: "sparkle")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(ColumnaPalette.bronze.opacity(0.35))
                    .offset(x: -22, y: 6)
                Image(systemName: "sparkle")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(ColumnaPalette.parchment.opacity(0.22))
                    .offset(x: 18, y: -8)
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
            VStack(spacing: 10) {
                ZStack {
                    if day.isCurrent {
                        Circle()
                            .stroke(ColumnaPalette.bronze, lineWidth: 3)
                            .frame(width: 86, height: 86)
                        Circle()
                            .stroke(ColumnaPalette.bronze.opacity(0.45), lineWidth: 2)
                            .frame(width: 98, height: 98)
                    }

                    Circle()
                        .fill(fill)
                        .frame(width: day.isCurrent ? 72 : 64, height: day.isCurrent ? 72 : 64)
                        .shadow(
                            color: day.isCurrent ? ColumnaPalette.bronze.opacity(0.45) : .black.opacity(0.25),
                            radius: day.isCurrent ? 12 : 5,
                            y: 4
                        )

                    Image(systemName: day.isCurrent ? "star.fill" : (day.isCompleted ? "checkmark" : "star.fill"))
                        .font(.system(size: day.isCurrent ? 26 : 18, weight: .bold))
                        .foregroundStyle(glyphColor)
                }

                Text(day.isCurrent ? "Today" : "Day \(day.number)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(day.isCurrent ? ColumnaPalette.parchment : ColumnaPalette.parchment.opacity(0.42))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility)
    }

    private var fill: Color {
        if day.isCurrent { return ColumnaPalette.bronze }
        if day.isCompleted { return ColumnaPalette.journeyNodePast }
        return ColumnaPalette.journeyNodePast
    }

    private var glyphColor: Color {
        if day.isCurrent { return ColumnaPalette.parchment }
        return ColumnaPalette.parchment.opacity(0.35)
    }

    private var accessibility: String {
        let status = day.isCurrent ? "today" : "completed"
        return "Day \(day.number), \(status), \(day.sectionRangeLabel), \(day.title). Opens Catechism in Safari."
    }
}

private struct JourneyBackdrop: View {
    var body: some View {
        ZStack {
            ColumnaPalette.journeyNight
            Circle()
                .fill(ColumnaPalette.column.opacity(0.16))
                .frame(width: 260, height: 260)
                .offset(x: 130, y: 80)
                .blur(radius: 10)
            Circle()
                .fill(ColumnaPalette.bronze.opacity(0.08))
                .frame(width: 200, height: 200)
                .offset(x: -140, y: 420)
                .blur(radius: 8)
            // Quiet column hint — not a mascot, not busy
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(ColumnaPalette.parchment.opacity(0.04))
                .frame(width: 36, height: 120)
                .offset(x: 148, y: 240)
            Capsule()
                .fill(ColumnaPalette.parchment.opacity(0.05))
                .frame(width: 56, height: 10)
                .offset(x: 148, y: 178)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview {
    JourneyView()
}
