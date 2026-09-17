//
//  Reflection.swift
//  Columna
//
//  A note written after a sitting. Stored locally with SwiftData.
//

import Foundation
import SwiftData

@Model
final class Reflection {
    var title: String
    var body: String
    var createdAt: Date
    var dayNumber: Int?
    var sourceURLString: String?

    init(
        title: String,
        body: String,
        createdAt: Date = .now,
        dayNumber: Int? = nil,
        sourceURLString: String? = nil
    ) {
        self.title = title
        self.body = body
        self.createdAt = createdAt
        self.dayNumber = dayNumber
        self.sourceURLString = sourceURLString
    }

    var preview: String {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 140 else { return trimmed }
        return String(trimmed.prefix(140)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}
