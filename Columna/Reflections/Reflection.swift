import Foundation
import SwiftData

@Model
final class Reflection {
    var title: String
    var body: String
    var createdAt: Date
    var updatedAt: Date = Date.now
    var dayNumber: Int?
    var sourceURLString: String?
    var isPinned: Bool = false
    var pinnedAt: Date?

    init(
        title: String,
        body: String,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        dayNumber: Int? = nil,
        sourceURLString: String? = nil,
        isPinned: Bool = false,
        pinnedAt: Date? = nil
    ) {
        self.title = title
        self.body = body
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.dayNumber = dayNumber
        self.sourceURLString = sourceURLString
        self.isPinned = isPinned
        self.pinnedAt = pinnedAt
    }

    var preview: String {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 140 else { return trimmed }
        return String(trimmed.prefix(140)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    func rename(to newTitle: String) {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        title = trimmed.isEmpty ? ReflectionLibrary.fallbackTitle : trimmed
        updatedAt = .now
    }

    func setPinned(_ pinned: Bool, at date: Date = .now) {
        isPinned = pinned
        pinnedAt = pinned ? date : nil
        updatedAt = date
    }
}

enum ReflectionLibrary {
    static let fallbackTitle = "Reflection"

    static func matches(title: String, body: String, query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return true }
        return title.localizedStandardContains(needle) || body.localizedStandardContains(needle)
    }

    static func resolvedTitle(_ title: String, fallback: String = fallbackTitle) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        let fallbackTrimmed = fallback.trimmingCharacters(in: .whitespacesAndNewlines)
        return fallbackTrimmed.isEmpty ? fallbackTitle : fallbackTrimmed
    }

    static func sorted(_ notes: [Reflection]) -> [Reflection] {
        notes.sorted(by: precedes)
    }

    static func precedes(_ lhs: Reflection, _ rhs: Reflection) -> Bool {
        if lhs.isPinned != rhs.isPinned {
            return lhs.isPinned && !rhs.isPinned
        }
        if lhs.isPinned && rhs.isPinned {
            let left = lhs.pinnedAt ?? lhs.createdAt
            let right = rhs.pinnedAt ?? rhs.createdAt
            if left != right { return left > right }
        }
        if lhs.createdAt != rhs.createdAt {
            return lhs.createdAt > rhs.createdAt
        }
        return lhs.updatedAt > rhs.updatedAt
    }
}
