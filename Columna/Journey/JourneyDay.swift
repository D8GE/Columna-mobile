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

    /// Current and upcoming sittings open the lesson callout; past days stay still.
    var isInteractive: Bool { isOnCurriculum && !isCompleted }

    var sectionRangeLabel: String {
        if startParagraph == endParagraph { return "§ \(startParagraph)" }
        return "§§ \(startParagraph)–\(endParagraph)"
    }

    /// About a week behind today when the previous Course section is still close.
    static let adjacentDayCount = 7

    /// Each Course section is ten sittings (Prologue is days 1–10).
    static let courseSectionLength = 10

    static func visiblePath(
        completedDay: Int,
        catalog: [CurriculumDay] = CatechismCatalog.days,
        adjacentDays: Int = adjacentDayCount
    ) -> [JourneyDay] {
        let total = max(catalog.count, 1)
        let finished = min(max(completedDay, 0), total)
        let allDone = finished >= total
        let frontier = allDone ? total : min(finished + 1, total)
        let sectionStart = ((frontier - 1) / courseSectionLength) * courseSectionLength + 1
        let sectionEnd = min(sectionStart + courseSectionLength - 1, catalog.count)
        let start = max(1, min(sectionStart, frontier - adjacentDays))
        let end = sectionEnd
        return (start...end).map { dayNumber in
            if dayNumber >= 1, dayNumber <= catalog.count {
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
            return placeholder(number: dayNumber, isCompleted: dayNumber <= finished)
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
