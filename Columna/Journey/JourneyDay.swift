import Foundation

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

    let isOnCurriculum: Bool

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

    static let courseSectionLength = 10

    static func visiblePath(
        completedDay: Int,
        catalog: [CurriculumDay] = CatechismCatalog.days
    ) -> [JourneyDay] {
        let total = max(catalog.count, 1)
        let finished = min(max(completedDay, 0), total)
        let allDone = finished >= total
        let frontier = allDone ? total : min(finished + 1, total)
        let bounds = partBounds(containing: frontier, in: catalog)
        let start = bounds.start
        let end = min(bounds.end, catalog.count)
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

    private static func partBounds(containing day: Int, in catalog: [CurriculumDay]) -> (start: Int, end: Int) {
        guard !catalog.isEmpty else { return (1, 1) }
        let index = min(max(day, 1), catalog.count) - 1
        let part = catalog[index].part
        var start = index
        var end = index
        while start > 0, catalog[start - 1].part == part {
            start -= 1
        }
        while end + 1 < catalog.count, catalog[end + 1].part == part {
            end += 1
        }
        return (start + 1, end + 1)
    }
}
