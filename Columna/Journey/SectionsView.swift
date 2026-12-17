import SwiftData
import SwiftUI

struct SectionsView: View {
    let completedDay: Int
    let readingText: ReadingText

    init(completedDay: Int, readingText: ReadingText = .catechism) {
        self.completedDay = completedDay
        self.readingText = readingText
    }

    var body: some View {
        switch readingText {
        case .catechism:
            CatechismSectionsList(completedDay: completedDay)
        case .bible:
            BibleSectionsList(completedDay: completedDay)
        }
    }
}

private struct CatechismSectionsList: View {
    let completedDay: Int

    @AppStorage(JourneyPartOrder.prayerFirstKey) private var startsWithChristianPrayer = false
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
            .softTopScrollEdge()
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
                .presentationBackground(ColumnaPalette.vaticanField)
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

private enum BibleOutlineRow: Identifiable {
    enum RowID: Hashable {
        case book(String)
        case sitting(Int)
    }

    case book(BibleBookOutline)
    case sitting(BibleBookSitting)

    var id: RowID {
        switch self {
        case .book(let book):
            .book(book.id)
        case .sitting(let sitting):
            .sitting(sitting.day)
        }
    }
}

private struct BibleSectionsList: View {
    let completedDay: Int

    @AppStorage(BibleChaptersPerDay.storageKey) private var chaptersPerDay = BibleChaptersPerDay.defaultValue
    @State private var presentedBible: BibleReading?
    @State private var expandedBookIDs: Set<String>
    @State private var hasScrolledToCurrent = false

    init(completedDay: Int) {
        self.completedDay = completedDay
        let chapters = BibleChaptersPerDay.current()
        let books = BibleCatalog.bookOutlines(chaptersPerDay: chapters)
        let total = BibleCatalog.days(chaptersPerDay: chapters).count
        let available = min(completedDay + 1, max(total, 1))
        let currentBookID = books.first {
            $0.containsCurrent(availableDay: available, completedDay: completedDay, totalDays: total)
        }?.id
        _expandedBookIDs = State(initialValue: currentBookID.map { [$0] } ?? [])
    }

    var body: some View {
        let testaments = BibleCatalog.testamentOutlines(chaptersPerDay: chaptersPerDay)
        let totalDays = BibleCatalog.days(chaptersPerDay: chaptersPerDay).count
        let availableDay = min(completedDay + 1, max(totalDays, 1))

        ScrollViewReader { proxy in
            List {
                ForEach(testaments) { testament in
                    Section {
                        ForEach(visibleRows(for: testament)) { row in
                            switch row {
                            case .book(let book):
                                let expanded = expandedBookIDs.contains(book.id)
                                BibleBookHeaderRow(
                                    title: book.displayName,
                                    chapterCountLabel: book.chapterCountLabel,
                                    isExpanded: expanded,
                                    isCompleted: book.isCompleted(relativeTo: completedDay),
                                    isCurrent: book.containsCurrent(
                                        availableDay: availableDay,
                                        completedDay: completedDay,
                                        totalDays: totalDays
                                    ),
                                    isLocked: book.isLocked(
                                        availableDay: availableDay,
                                        completedDay: completedDay,
                                        totalDays: totalDays
                                    ),
                                    onToggle: { toggleBook(book.id) }
                                )
                                .equatable()
                                .id(row.id)

                            case .sitting(let sitting):
                                let locked = sitting.isLocked(
                                    availableDay: availableDay,
                                    completedDay: completedDay,
                                    totalDays: totalDays
                                )
                                let current = sitting.isCurrent(
                                    availableDay: availableDay,
                                    completedDay: completedDay,
                                    totalDays: totalDays
                                )
                                let completed = sitting.isCompleted(relativeTo: completedDay)
                                BibleSittingRow(
                                    chapterLabel: sitting.chapterLabel,
                                    dayLabel: sitting.dayLabel,
                                    isLocked: locked,
                                    isCurrent: current,
                                    isCompleted: completed,
                                    onSelect: {
                                        guard !locked else { return }
                                        presentedBible = BibleReading(
                                            dayNumber: sitting.day,
                                            title: sitting.title
                                        )
                                    }
                                )
                                .equatable()
                                .id(row.id)
                            }
                        }
                    } header: {
                        Text(testament.title)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(ColumnaPalette.inkMuted)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .softTopScrollEdge()
            .scrollContentBackground(.hidden)
            .background(ColumnaPalette.parchment.ignoresSafeArea())
            .onAppear {
                guard !hasScrolledToCurrent else { return }
                hasScrolledToCurrent = true
                guard completedDay < totalDays else { return }
                DispatchQueue.main.async {
                    proxy.scrollTo(BibleOutlineRow.RowID.sitting(availableDay), anchor: .center)
                }
            }
        }
        .navigationTitle("Books")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $presentedBible) { reading in
            BibleReaderView(reading: reading)
                .presentationBackground(ColumnaPalette.parchment)
        }
    }

    private func toggleBook(_ bookID: String) {
        withAnimation(.snappy(duration: 0.22)) {
            if expandedBookIDs.contains(bookID) {
                expandedBookIDs.remove(bookID)
            } else {
                expandedBookIDs.insert(bookID)
            }
        }
    }

    private func visibleRows(for testament: BibleTestamentOutline) -> [BibleOutlineRow] {
        var rows: [BibleOutlineRow] = []
        rows.reserveCapacity(testament.books.count)
        for book in testament.books {
            rows.append(.book(book))
            if expandedBookIDs.contains(book.id) {
                rows.reserveCapacity(rows.count + book.sittings.count)
                for sitting in book.sittings {
                    rows.append(.sitting(sitting))
                }
            }
        }
        return rows
    }
}

private struct BibleBookHeaderRow: View, Equatable {
    let title: String
    let chapterCountLabel: String
    let isExpanded: Bool
    let isCompleted: Bool
    let isCurrent: Bool
    let isLocked: Bool
    let onToggle: () -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.title == rhs.title
            && lhs.chapterCountLabel == rhs.chapterCountLabel
            && lhs.isExpanded == rhs.isExpanded
            && lhs.isCompleted == rhs.isCompleted
            && lhs.isCurrent == rhs.isCurrent
            && lhs.isLocked == rhs.isLocked
    }

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                Image(systemName: statusSymbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(statusColor)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ColumnaPalette.ink)
                        .multilineTextAlignment(.leading)
                    Text(chapterCountLabel)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ColumnaPalette.inkMuted)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ColumnaPalette.inkMuted)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(ColumnaPalette.surface)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(chapterCountLabel)")
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint(isExpanded ? "Collapses this book." : "Expands this book.")
    }

    private var statusSymbol: String {
        if isCompleted { return "checkmark.circle.fill" }
        if isCurrent { return "star.fill" }
        if isLocked { return "lock.fill" }
        return "circle"
    }

    private var statusColor: Color {
        if isCompleted { return ColumnaPalette.completed }
        if isCurrent { return ColumnaPalette.bronzeDeep }
        if isLocked { return ColumnaPalette.inkMuted.opacity(0.35) }
        return ColumnaPalette.completed
    }
}

private struct BibleSittingRow: View, Equatable {
    let chapterLabel: String
    let dayLabel: String
    let isLocked: Bool
    let isCurrent: Bool
    let isCompleted: Bool
    let onSelect: () -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.chapterLabel == rhs.chapterLabel
            && lhs.dayLabel == rhs.dayLabel
            && lhs.isLocked == rhs.isLocked
            && lhs.isCurrent == rhs.isCurrent
            && lhs.isCompleted == rhs.isCompleted
    }

    var body: some View {
        Button(action: onSelect) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: rowSymbol)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(rowSymbolColor)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 3) {
                    Text(chapterLabel)
                        .font(.body.weight(isCurrent ? .semibold : .regular))
                        .foregroundStyle(isLocked ? ColumnaPalette.inkMuted.opacity(0.45) : ColumnaPalette.ink)
                        .multilineTextAlignment(.leading)
                    Text(dayLabel)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(isLocked ? ColumnaPalette.inkMuted.opacity(0.35) : ColumnaPalette.inkMuted)
                }

                Spacer(minLength: 0)

                if isCurrent {
                    Text("Up next")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(ColumnaPalette.onBronze)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(ColumnaPalette.bronzeDeep))
                }
            }
            .padding(.leading, 12)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isLocked)
        .listRowBackground(
            isCurrent
                ? ColumnaPalette.bronze.opacity(0.16)
                : ColumnaPalette.surface
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isLocked ? [] : .isButton)
        .accessibilityHint(isLocked ? "" : "Opens Bible reader.")
    }

    private var rowSymbol: String {
        if isLocked { return "lock.fill" }
        if isCurrent { return "star.fill" }
        if isCompleted { return "checkmark.circle.fill" }
        return "circle"
    }

    private var rowSymbolColor: Color {
        if isLocked { return ColumnaPalette.inkMuted.opacity(0.35) }
        if isCurrent { return ColumnaPalette.bronzeDeep }
        return ColumnaPalette.completed
    }

    private var accessibilityLabel: String {
        var parts = [chapterLabel, dayLabel]
        if isCurrent { parts.append("up next") }
        if isLocked { parts.append("locked") }
        return parts.joined(separator: ", ")
    }
}

#Preview("Catechism") {
    NavigationStack {
        SectionsView(completedDay: 0, readingText: .catechism)
    }
    .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}

#Preview("Bible") {
    NavigationStack {
        SectionsView(completedDay: 0, readingText: .bible)
    }
    .modelContainer(for: [Reflection.self, ReaderPreferences.self], inMemory: true)
}
