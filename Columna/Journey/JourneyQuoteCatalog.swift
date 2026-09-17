//
//  JourneyQuoteCatalog.swift
//  Columna
//
//  Short lines for the empty pockets of the winding path. Bundled on-device
//  and keyed to each 10-day Course section so they never shuffle.
//

import Foundation

struct JourneyQuote: Decodable, Hashable {
    let text: String
    let source: String?
}

struct JourneySectionQuotes: Decodable, Hashable {
    let sectionStartDay: Int
    let quotes: [JourneyQuote]
}

private struct JourneyQuotesFile: Decodable {
    let quotes: [JourneySectionQuotes]
}

enum JourneyQuoteCatalog {
    private static let file: JourneyQuotesFile = load()

    private static let byStart: [Int: [JourneyQuote]] = Dictionary(
        uniqueKeysWithValues: file.quotes.map { ($0.sectionStartDay, $0.quotes) }
    )

    static func quote(forDay day: Int, pocketIndex: Int) -> JourneyQuote? {
        let length = JourneyDay.courseSectionLength
        let start = ((max(day, 1) - 1) / length) * length + 1
        let list = byStart[start] ?? []
        guard list.indices.contains(pocketIndex) else { return nil }
        return list[pocketIndex]
    }

    private static func load() -> JourneyQuotesFile {
        guard let url = Bundle.main.url(forResource: "journey-quotes", withExtension: "json") else {
            preconditionFailure("Missing journey-quotes.json in the app bundle.")
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(JourneyQuotesFile.self, from: data)
        } catch {
            preconditionFailure("Unable to decode journey-quotes.json: \(error)")
        }
    }
}
