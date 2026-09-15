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

enum CatechismCatalog {
    static let pageMap: VaticanPageMapFile = load("vatican-page-map")
    static let curriculum: JourneyCurriculumFile = load("journey-curriculum")

    static var days: [CurriculumDay] { curriculum.days }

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
