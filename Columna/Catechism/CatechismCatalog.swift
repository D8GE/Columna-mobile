//
//  CatechismCatalog.swift
//  Columna
//
//  Loads paragraph → Vatican page ranges and the day curriculum.
//  Body text of the CCC is never stored — only numbers, titles, and page codes.
//  The path can place Christian Prayer immediately after the Prologue.
//

import Foundation

struct VaticanPageMapFile: Decodable {
    let urlPattern: String
    let ranges: [VaticanPageRange]
}

struct VaticanPageRange: Decodable {
    let from: Int
    let to: Int
    let page: String
}

struct JourneyCurriculumFile: Decodable {
    let chunkingRule: String
    let days: [CurriculumDay]
}

struct CurriculumDay: Decodable, Identifiable, Hashable {
    let day: Int
    /// Stable sitting id from the bundled curriculum, independent of path order.
    let canonicalDay: Int
    let from: Int
    let to: Int
    let page: String
    let title: String
    let part: String
    let paragraphCount: Int

    var id: Int { day }

    var sectionRangeLabel: String {
        if from == to { return "§ \(from)" }
        return "§§ \(from)–\(to)"
    }

    enum CodingKeys: String, CodingKey {
        case day, from, to, page, title, part, paragraphCount
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let jsonDay = try container.decode(Int.self, forKey: .day)
        day = jsonDay
        canonicalDay = jsonDay
        from = try container.decode(Int.self, forKey: .from)
        to = try container.decode(Int.self, forKey: .to)
        page = try container.decode(String.self, forKey: .page)
        title = try container.decode(String.self, forKey: .title)
        part = try container.decode(String.self, forKey: .part)
        paragraphCount = try container.decode(Int.self, forKey: .paragraphCount)
    }

    init(
        day: Int,
        canonicalDay: Int,
        from: Int,
        to: Int,
        page: String,
        title: String,
        part: String,
        paragraphCount: Int
    ) {
        self.day = day
        self.canonicalDay = canonicalDay
        self.from = from
        self.to = to
        self.page = page
        self.title = title
        self.part = part
        self.paragraphCount = paragraphCount
    }

    func remapped(to sequentialDay: Int) -> CurriculumDay {
        CurriculumDay(
            day: sequentialDay,
            canonicalDay: canonicalDay,
            from: from,
            to: to,
            page: page,
            title: title,
            part: part,
            paragraphCount: paragraphCount
        )
    }
}

/// Consecutive curriculum days that share a CCC heading (title + part).
struct CatechismSection: Identifiable, Hashable {
    let startDay: Int
    var id: Int { startDay }
    let endDay: Int
    let title: String
    let part: String
    let startParagraph: Int
    let endParagraph: Int

    var dayLabel: String {
        if startDay == endDay { return "Day \(startDay)" }
        return "Days \(startDay)–\(endDay)"
    }

    var sectionRangeLabel: String {
        if startParagraph == endParagraph { return "§ \(startParagraph)" }
        return "§§ \(startParagraph)–\(endParagraph)"
    }

    func contains(day: Int) -> Bool {
        (startDay...endDay).contains(day)
    }

    func isLocked(relativeTo availableDay: Int, completedDay: Int, totalDays: Int) -> Bool {
        if completedDay >= totalDays { return false }
        if startDay <= availableDay { return false }
        return !CatechismCatalog.hasCompletedSitting(in: self)
    }

    func isCompleted(relativeTo completedDay: Int) -> Bool {
        endDay <= completedDay || CatechismCatalog.isSectionFullyCompleted(self)
    }

    func containsCurrent(availableDay: Int, completedDay: Int, totalDays: Int) -> Bool {
        completedDay < totalDays && contains(day: availableDay)
    }

    /// Open the next unfinished sitting when this section is in progress; otherwise the first day.
    func landingDay(availableDay: Int, completedDay: Int, totalDays: Int) -> Int {
        containsCurrent(availableDay: availableDay, completedDay: completedDay, totalDays: totalDays)
            ? availableDay
            : startDay
    }
}

struct CatechismPartOutline: Identifiable, Hashable {
    let name: String
    var id: String { name }
    let sections: [CatechismSection]

    var startDay: Int { sections.first?.startDay ?? 1 }
    var endDay: Int { sections.last?.endDay ?? startDay }

    func contains(day: Int) -> Bool {
        (startDay...endDay).contains(day)
    }
}

/// Celebration payload after the last sitting of a CCC part (Prologue, Christian Prayer, …).
struct JourneySectionCompletion: Hashable {
    let finishedPartName: String
    let nextPartName: String?
    let nextSectionTitle: String?
}

enum JourneyPartOrder {
    static let prayerFirstKey = "startsWithChristianPrayer"

    /// After the Prologue, Part Four comes first unless the reader opts into printed CCC order.
    static func startsWithChristianPrayer(in defaults: UserDefaults = .standard) -> Bool {
        guard defaults.object(forKey: prayerFirstKey) != nil else { return true }
        return defaults.bool(forKey: prayerFirstKey)
    }
}

enum CatechismCatalog {
    static let prologuePartName = "Prologue"
    static let christianPrayerPartName = "Christian Prayer"

    static let pageMap: VaticanPageMapFile = load("vatican-page-map")
    static let curriculum: JourneyCurriculumFile = load("journey-curriculum")

    static var days: [CurriculumDay] {
        orderedDays(prayerFirst: JourneyPartOrder.startsWithChristianPrayer())
    }

    static var sections: [CatechismSection] { groupedSections(from: days) }

    static var partsOutline: [CatechismPartOutline] { groupedParts(from: sections) }

    /// Printed-order sittings for a CCC pillar. Independent of Journey path order.
    static func sittings(in part: CatechismPart) -> [CurriculumDay] {
        curriculum.days.filter { $0.part == part.catalogName }
    }

    static func day(_ number: Int) -> CurriculumDay? {
        let path = days
        guard number >= 1, number <= path.count else { return nil }
        return path[number - 1]
    }

    static func part(containingDay day: Int) -> CatechismPartOutline? {
        partsOutline.first { $0.contains(day: day) }
    }

    /// Non-nil when every sitting in the part that contains `canonicalDay` is finished.
    static func sectionCompletion(afterFinishingCanonicalDay canonicalDay: Int) -> JourneySectionCompletion? {
        guard let sitting = days.first(where: { $0.canonicalDay == canonicalDay }) else { return nil }
        guard let finished = part(containingDay: sitting.day) else { return nil }
        let range = finished.startDay...finished.endDay
        let sittings = days.filter { range.contains($0.day) }
        let done = JourneyProgress.completedCanonicalDays()
        guard !sittings.isEmpty, sittings.allSatisfy({ done.contains($0.canonicalDay) }) else { return nil }
        let next = partsOutline.drop(while: { $0.id != finished.id }).dropFirst().first
        return JourneySectionCompletion(
            finishedPartName: finished.name,
            nextPartName: next?.name,
            nextSectionTitle: next?.sections.first?.title
        )
    }

    static func orderedDays(
        prayerFirst: Bool,
        source: [CurriculumDay] = curriculum.days
    ) -> [CurriculumDay] {
        let sequence: [CurriculumDay]
        if prayerFirst {
            var prologue: [CurriculumDay] = []
            var prayer: [CurriculumDay] = []
            var remainder: [CurriculumDay] = []
            for sitting in source {
                switch sitting.part {
                case prologuePartName: prologue.append(sitting)
                case christianPrayerPartName: prayer.append(sitting)
                default: remainder.append(sitting)
                }
            }
            sequence = prologue + prayer + remainder
        } else {
            sequence = source
        }
        return sequence.enumerated().map { index, sitting in
            sitting.remapped(to: index + 1)
        }
    }

    static func hasCompletedSitting(in section: CatechismSection) -> Bool {
        let done = JourneyProgress.completedCanonicalDays()
        return sittings(in: section).contains { done.contains($0.canonicalDay) }
    }

    static func isSectionFullyCompleted(_ section: CatechismSection) -> Bool {
        let sittings = sittings(in: section)
        guard !sittings.isEmpty else { return false }
        let done = JourneyProgress.completedCanonicalDays()
        return sittings.allSatisfy { done.contains($0.canonicalDay) }
    }

    private static func sittings(in section: CatechismSection) -> ArraySlice<CurriculumDay> {
        let path = days
        let lower = max(section.startDay - 1, 0)
        let upper = min(section.endDay, path.count)
        guard lower < upper else { return [] }
        return path[lower..<upper]
    }

    /// Binary search of compact Wikipedia TOC ranges.
    static func pageCode(forParagraph paragraph: Int) -> String? {
        let ranges = pageMap.ranges
        var low = 0
        var high = ranges.count - 1
        while low <= high {
            let mid = (low + high) / 2
            let range = ranges[mid]
            if paragraph < range.from {
                high = mid - 1
            } else if paragraph > range.to {
                low = mid + 1
            } else {
                return range.page
            }
        }
        return nil
    }

    private static func groupedSections(from days: [CurriculumDay]) -> [CatechismSection] {
        var result: [CatechismSection] = []
        for day in days {
            if let last = result.last, last.title == day.title, last.part == day.part {
                result[result.count - 1] = CatechismSection(
                    startDay: last.startDay,
                    endDay: day.day,
                    title: last.title,
                    part: last.part,
                    startParagraph: last.startParagraph,
                    endParagraph: day.to
                )
            } else {
                result.append(
                    CatechismSection(
                        startDay: day.day,
                        endDay: day.day,
                        title: day.title,
                        part: day.part,
                        startParagraph: day.from,
                        endParagraph: day.to
                    )
                )
            }
        }
        return result
    }

    private static func groupedParts(from sections: [CatechismSection]) -> [CatechismPartOutline] {
        var result: [CatechismPartOutline] = []
        for section in sections {
            if let last = result.last, last.name == section.part {
                result[result.count - 1] = CatechismPartOutline(
                    name: last.name,
                    sections: last.sections + [section]
                )
            } else {
                result.append(CatechismPartOutline(name: section.part, sections: [section]))
            }
        }
        return result
    }

    private static func load<T: Decodable>(_ name: String) -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            preconditionFailure("Missing \(name).json in the app bundle.")
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            preconditionFailure("Unable to decode \(name).json: \(error)")
        }
    }
}
