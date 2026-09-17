//
//  CatechismCatalog.swift
//  Columna
//
//  Loads paragraph → Vatican page ranges and the day curriculum.
//  Body text of the CCC is never stored — only numbers, titles, and page codes.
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
        return startDay > availableDay
    }

    func isCompleted(relativeTo completedDay: Int) -> Bool {
        endDay <= completedDay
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
}

enum CatechismCatalog {
    static let pageMap: VaticanPageMapFile = load("vatican-page-map")
    static let curriculum: JourneyCurriculumFile = load("journey-curriculum")

    static var days: [CurriculumDay] { curriculum.days }

    static let sections: [CatechismSection] = groupedSections(from: days)

    static let partsOutline: [CatechismPartOutline] = groupedParts(from: sections)

    static func day(_ number: Int) -> CurriculumDay? {
        guard number >= 1, number <= days.count else { return nil }
        return days[number - 1]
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
