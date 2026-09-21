//
//  CatechismPart.swift
//  Columna
//

import SwiftUI

/// The four parts of the Catechism of the Catholic Church.
enum CatechismPart: Int, CaseIterable, Identifiable, Hashable {
    case professionOfFaith = 1
    case celebrationOfMystery
    case lifeInChrist
    case christianPrayer

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .professionOfFaith:
            "Profession of Faith"
        case .celebrationOfMystery:
            "Celebration of the Mystery"
        case .lifeInChrist:
            "Life in Christ"
        case .christianPrayer:
            "Christian Prayer"
        }
    }

    /// Matches `part` strings in `journey-curriculum.json`.
    var catalogName: String { title }

    var subtitle: String {
        switch self {
        case .professionOfFaith:
            "Creed"
        case .celebrationOfMystery:
            "Sacraments"
        case .lifeInChrist:
            "Moral life"
        case .christianPrayer:
            "Prayer"
        }
    }

    var symbolName: String {
        switch self {
        case .professionOfFaith:
            "book.closed.fill"
        case .celebrationOfMystery:
            "drop.fill"
        case .lifeInChrist:
            "heart.fill"
        case .christianPrayer:
            "sparkles"
        }
    }

    var tint: Color {
        switch self {
        case .professionOfFaith:
            Color(red: 0.72, green: 0.52, blue: 0.22)
        case .celebrationOfMystery:
            Color(red: 0.22, green: 0.48, blue: 0.50)
        case .lifeInChrist:
            Color(red: 0.70, green: 0.32, blue: 0.24)
        case .christianPrayer:
            Color(red: 0.33, green: 0.38, blue: 0.62)
        }
    }
}
