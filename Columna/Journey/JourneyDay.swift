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

    /// Real curriculum sitting, versus a decorative node outside the catalog.
    let isOnCurriculum: Bool

    /// Curriculum sittings open the lesson callout. Past days can be reread;
    /// upcoming days stay locked until the sitting before is finished.
    var isInteractive: Bool { isOnCurriculum }

    func presented(isCompleted: Bool, isCurrent: Bool) -> JourneyDay {
        JourneyDay(
            number: number,
            startParagraph: startParagraph,
            endParagraph: endParagraph,
            pageCode: pageCode,
            title: title,
            part: part,
            isCompleted: isCompleted,
            isCurrent: isCurrent,
            isOnCurriculum: isOnCurriculum
        )
    }

    var sectionRangeLabel: String {
        if startParagraph == endParagraph { return "§ \(startParagraph)" }
        return "§§ \(startParagraph)–\(endParagraph)"
    }

    /// Quote pockets still group by ten sittings so the bundled lines stay stable.
    static let courseSectionLength = 10

    /// Nodes for every sitting in the CCC part that contains the next unfinished day.
    static func visiblePath(
        completedDay: Int,
        catalog: [CurriculumDay] = CatechismCatalog.days
    ) -> [JourneyDay] {
        let total = max(catalog.count, 1)
        let finished = min(max(completedDay, 0), total)
        let allDone = finished >= total
        let frontier = allDone ? total : min(finished + 1, total)
        let part = CatechismCatalog.part(containingDay: frontier)
        let start = part?.startDay ?? 1
        let end = min(part?.endDay ?? total, catalog.count)
        guard start <= end else { return [] }
        return (start...end).map { dayNumber in
            let chunk = catalog[dayNumber - 1]
            return JourneyDay(
                number: chunk.day,
                startParagraph: chunk.from,
                endParagraph: chunk.to,
                pageCode: chunk.page,
                title: chunk.title,
                part: chunk.part,
                isCompleted: chunk.day <= finished,
                isCurrent: !allDone && chunk.day == frontier,
                isOnCurriculum: true
            )
        }
    }

    static func placeholder(number: Int, isCompleted: Bool) -> JourneyDay {
        JourneyDay(
            number: number,
            startParagraph: 0,
            endParagraph: 0,
            pageCode: "",
            title: "",
            part: "",
            isCompleted: isCompleted,
            isCurrent: false,
            isOnCurriculum: false
        )
    }
}
