//
//  JourneyDay.swift
//  Columna
//

import Foundation

/// One checkpoint on the ordered Catechism path. Stubs only — no CCC text.
struct JourneyDay: Identifiable, Hashable {
    let number: Int
    var id: Int { number }

    /// Placeholder for a future §§ range label (e.g. "§§ 1–25").
    let sectionRangeLabel: String

    /// Light stub; nil until reading time is tracked.
    let minutesRead: Int?

    let isCompleted: Bool
    let isCurrent: Bool

    static let placeholders: [JourneyDay] = {
        let current = 3
        return (1...14).map { day in
            JourneyDay(
                number: day,
                sectionRangeLabel: "§§ —",
                minutesRead: day < current ? 5 : nil,
                isCompleted: day < current,
                isCurrent: day == current
            )
        }
    }()
}
