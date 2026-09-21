//
//  SectionsView.swift
//  Columna
//
//  Overview of CCC headings and their journey days. Future sections stay locked.
//

import SwiftData
import SwiftUI

struct SectionsView: View {
    let completedDay: Int

    @AppStorage(JourneyPartOrder.prayerFirstKey) private var startsWithChristianPrayer = true
    @State private var presentedLink: CatechismLink?
    @State private var expandedPartIDs: Set<String>

    private var totalDays: Int { CatechismCatalog.days.count }
    private var availableDay: Int { min(completedDay + 1, max(totalDays, 1)) }

    init(completedDay: Int) {
        self.completedDay = completedDay
        let total = CatechismCatalog.days.count
        let available = min(completedDay + 1, max(total, 1))
        let currentPart = CatechismCatalog.sections
            .first { $0.containsCurrent(availableDay: available, completedDay: completedDay, totalDays: total) }?
            .part
        _expandedPartIDs = State(initialValue: currentPart.map { [$0] } ?? [])
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                ForEach(CatechismCatalog.partsOutline) { part in
                    let expanded = expandedPartIDs.contains(part.id)
                    Section {
                        partToggleRow(part, expanded: expanded)
                        if expanded {
                            ForEach(part.sections) { section in
                                sectionRow(section)
                                    .id(section.id)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .id(startsWithChristianPrayer)
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollContentBackground(.hidden)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .onAppear {
                if let current = CatechismCatalog.sections.first(where: {
                    $0.containsCurrent(availableDay: availableDay, completedDay: completedDay, totalDays: totalDays)
                }) {
                    DispatchQueue.main.async {
                        proxy.scrollTo(current.id, anchor: .center)
                    }
                }
            }
        }
        .navigationTitle("Sections")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $presentedLink) { link in
            CatechismReaderView(
                url: link.url,
                readingTitle: link.title,
                dayNumber: link.dayNumber,
                canonicalDay: link.canonicalDay
            )
                .presentationBackground(ColumnaPalette.parchment)
        }
    }

    private func partToggleRow(_ part: CatechismPartOutline, expanded: Bool) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.22)) {
                if expanded {
                    expandedPartIDs.remove(part.id)
                } else {
                    expandedPartIDs.insert(part.id)
                }
            }
        } label: {
            HStack(spacing: 12) {
                Text(part.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.ink)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .rotationEffect(.degrees(expanded ? 90 : 0))
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(ColumnaPalette.surface)
        .accessibilityLabel(part.name)
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
        .accessibilityHint(expanded ? "Collapses this part." : "Expands this part.")
    }

    @ViewBuilder
    private func sectionRow(_ section: CatechismSection) -> some View {
        let locked = section.isLocked(relativeTo: availableDay, completedDay: completedDay, totalDays: totalDays)
        let current = section.containsCurrent(availableDay: availableDay, completedDay: completedDay, totalDays: totalDays)

        Button {
            guard !locked else { return }
            let landingDay = section.landingDay(availableDay: availableDay, completedDay: completedDay, totalDays: totalDays)
            presentedLink = CatechismLink(
                url: CatechismSource.url(forDay: landingDay),
                title: section.title,
                dayNumber: landingDay,
                canonicalDay: CatechismCatalog.day(landingDay)?.canonicalDay
            )
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: rowSymbol(locked: locked, current: current, section: section))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(rowSymbolColor(locked: locked, current: current))
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 4) {
                    Text(section.title)
                        .font(.body.weight(current ? .semibold : .regular))
                        .foregroundStyle(locked ? ColumnaPalette.inkMuted.opacity(0.45) : ColumnaPalette.ink)
                        .multilineTextAlignment(.leading)
                    Text("\(section.dayLabel) · \(section.sectionRangeLabel)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(locked ? ColumnaPalette.inkMuted.opacity(0.35) : ColumnaPalette.inkMuted)
                }

                Spacer(minLength: 0)

                if current {
                    Text("Up next")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(ColumnaPalette.onBronze)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(ColumnaPalette.bronzeDeep))
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .listRowBackground(
            current
                ? ColumnaPalette.bronze.opacity(0.16)
                : ColumnaPalette.surface
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel(for: section, locked: locked, current: current))
        .accessibilityAddTraits(locked ? [] : .isButton)
        .accessibilityHint(locked ? "" : "Opens Catechism reader.")
    }

    private func rowSymbol(locked: Bool, current: Bool, section: CatechismSection) -> String {
        if locked { return "lock.fill" }
        if current { return "star.fill" }
        if section.isCompleted(relativeTo: completedDay) { return "checkmark.circle.fill" }
        return "circle"
    }

    private func rowSymbolColor(locked: Bool, current: Bool) -> Color {
        if locked { return ColumnaPalette.inkMuted.opacity(0.35) }
        if current { return ColumnaPalette.bronzeDeep }
        return ColumnaPalette.completed
    }

    private func accessibilityLabel(for section: CatechismSection, locked: Bool, current: Bool) -> String {
        var parts = [section.title, section.dayLabel, section.sectionRangeLabel]
        if current { parts.append("up next") }
        if locked { parts.append("locked") }
        return parts.joined(separator: ", ")
    }
}

#Preview {
    NavigationStack {
        SectionsView(completedDay: 0)
    }
    .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
