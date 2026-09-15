//
//  JourneyDay.swift
//  Columna
//

import Foundation

/// One checkpoint on the ordered Catechism path. Numbers and titles only — no CCC text.
struct JourneyDay: Identifiable, Hashable {
    let number: Int
    var id: Int { number }

    let startParagraph: Int
    let endParagraph: Int
    let pageCode: String
    let title: String
    let part: String

    let isCompleted: Bool
    let isCurrent: Bool

    var sectionRangeLabel: String {
        if startParagraph == endParagraph { return "§ \(startParagraph)" }
        return "§§ \(startParagraph)–\(endParagraph)"
    }

    static func visiblePath(currentDay: Int, catalog: [CurriculumDay] = CatechismCatalog.days) -> [JourneyDay] {
        let frontier = min(max(currentDay, 1), catalog.count)
        return catalog.prefix(frontier).map { chunk in
            JourneyDay(
                number: chunk.day,
                startParagraph: chunk.from,
                endParagraph: chunk.to,
                pageCode: chunk.page,
                title: chunk.title,
                part: chunk.part,
                isCompleted: chunk.day < frontier,
                isCurrent: chunk.day == frontier
            )
        }
    }
}
