//
//  ReadingCourse.swift
//  Columna
//
//  Which sitting list the Journey path draws. The Catechism and the Bible
//  share the path, the streak, and the XP award. Each keeps its own plan.
//

import Foundation

enum ReadingCourse {
    static func storedText(in defaults: UserDefaults = .standard) -> ReadingText {
        let stored = defaults.string(forKey: ReadingText.storageKey) ?? ""
        return ReadingText(rawValue: stored) ?? .catechism
    }

    static func days(for text: ReadingText) -> [CurriculumDay] {
        switch text {
        case .catechism:
            CatechismCatalog.days
        case .bible:
            BibleCatalog.days
        }
    }
}
