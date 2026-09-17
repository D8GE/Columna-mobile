//
//  ReaderPreferences.swift
//  Columna
//
//  One local SwiftData row for reader chrome. CatechismWebView always
//  reads from here so every in-app vatican.va frame shares the same size.
//

import SwiftData
import SwiftUI

@Model
final class ReaderPreferences {
    var readingSize: Double

    init(readingSize: Double = ReaderZoom.defaultValue) {
        self.readingSize = readingSize
    }
}

enum ReaderPreferencesStore {
    private static let legacyAppStorageKey = "catechismReadingSize"

    @MainActor
    static func current(in context: ModelContext) -> ReaderPreferences {
        var descriptor = FetchDescriptor<ReaderPreferences>()
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }

        let created = ReaderPreferences(readingSize: migratedSize())
        context.insert(created)
        try? context.save()
        return created
    }

    @MainActor
    static func sizeBinding(
        in context: ModelContext,
        preferences: [ReaderPreferences]
    ) -> Binding<Double> {
        Binding(
            get: {
                ReaderZoom.clamp(preferences.first?.readingSize ?? ReaderZoom.defaultValue)
            },
            set: { newValue in
                let prefs = current(in: context)
                prefs.readingSize = ReaderZoom.clamp(newValue)
                try? context.save()
            }
        )
    }

    private static func migratedSize() -> Double {
        guard UserDefaults.standard.object(forKey: legacyAppStorageKey) != nil else {
            return ReaderZoom.defaultValue
        }
        let value = UserDefaults.standard.double(forKey: legacyAppStorageKey)
        UserDefaults.standard.removeObject(forKey: legacyAppStorageKey)
        return ReaderZoom.clamp(value)
    }
}
