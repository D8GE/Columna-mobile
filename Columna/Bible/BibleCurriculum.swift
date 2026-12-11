import Foundation

enum BibleChaptersPerDay {
    static let storageKey = "bibleChaptersPerDay"
    static let range = 1...5
    static let defaultValue = 4

    static func clamp(_ value: Int) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }

    static func current(in defaults: UserDefaults = .standard) -> Int {
        if defaults.object(forKey: storageKey) == nil {
            return defaultValue
        }
        return clamp(defaults.integer(forKey: storageKey))
    }

    static func set(_ value: Int, in defaults: UserDefaults = .standard) {
        defaults.set(clamp(value), forKey: storageKey)
    }
}

enum BibleCurriculumBuilder {
    private static let verseCap = 160
    private static let soloVerses = 150

    static func build(
        books: [BibleBook] = BibleText.books,
        chaptersPerDay: Int
    ) -> [CurriculumDay] {
        let maxChapters = BibleChaptersPerDay.clamp(chaptersPerDay)
        var days: [CurriculumDay] = []
        var dayNumber = 1
        for book in books {
            let counts = book.chapters.map(\.verseCount)
            for (startIndex, endIndex) in packBook(counts, maxChapters: maxChapters) {
                let start = startIndex + 1
                let end = endIndex + 1
                days.append(
                    CurriculumDay(
                        day: dayNumber,
                        canonicalDay: dayNumber,
                        from: start,
                        to: end,
                        page: book.id,
                        title: sittingTitle(book: book, start: start, end: end),
                        part: book.drName,
                        paragraphCount: end - start + 1
                    )
                )
                dayNumber += 1
            }
        }
        return days
    }

    static func chunkingRule(chaptersPerDay: Int) -> String {
        let n = BibleChaptersPerDay.clamp(chaptersPerDay)
        return """
        Walk the 73 books of the 1899 Douay-Rheims in Catholic canonical order. \
        Each sitting stays inside one book and takes up to \(n) chapters. \
        Adding a chapter that would push the sitting past \(verseCap) verses closes it early, \
        and a chapter of \(soloVerses) or more verses stands alone (Psalm 118, the 176-verse acrostic). \
        A one-chapter tail is rebalanced with the previous sitting when both results stay \
        within \(n) chapters and \(verseCap) verses. Every chapter appears in exactly one sitting. \
        Psalms keep Vulgate chapter numbers. In each day, from and to are chapter numbers, \
        page is the USFM book id, part is the Douay-Rheims book name, and paragraphCount \
        is the number of chapters in the sitting.
        """
    }

    /// Inclusive 0-based chapter index ranges for one book.
    static func packBook(_ counts: [Int], maxChapters: Int) -> [(Int, Int)] {
        let maxChapters = BibleChaptersPerDay.clamp(maxChapters)
        var groups: [(Int, Int)] = []
        var index = 0
        let total = counts.count
        while index < total {
            if counts[index] >= soloVerses {
                groups.append((index, index))
                index += 1
                continue
            }
            let start = index
            var verses = counts[index]
            index += 1
            while index < total, (index - start) < maxChapters {
                if counts[index] >= soloVerses { break }
                if verses + counts[index] > verseCap { break }
                verses += counts[index]
                index += 1
            }
            groups.append((start, index - 1))
        }

        if groups.count >= 2 {
            let previous = groups[groups.count - 2]
            let tail = groups[groups.count - 1]
            let previousLen = previous.1 - previous.0 + 1
            let tailLen = tail.1 - tail.0 + 1
            if tailLen == 1,
               counts[tail.0] < soloVerses,
               previousLen == maxChapters,
               previousLen >= 2 {
                let moved = previous.1
                let newPrevious = (previous.0, moved - 1)
                let newTail = (moved, tail.1)
                if verseSum(counts, newPrevious.0, newPrevious.1) <= verseCap,
                   verseSum(counts, newTail.0, newTail.1) <= verseCap {
                    groups[groups.count - 2] = newPrevious
                    groups[groups.count - 1] = newTail
                }
            } else if tailLen == 1,
                      counts[tail.0] < soloVerses,
                      previousLen < maxChapters {
                let merged = (previous.0, tail.1)
                let mergedLen = merged.1 - merged.0 + 1
                if mergedLen <= maxChapters,
                   verseSum(counts, merged.0, merged.1) <= verseCap {
                    groups[groups.count - 2] = merged
                    groups.removeLast()
                }
            }
        }
        return groups
    }

    private static func verseSum(_ counts: [Int], _ start: Int, _ end: Int) -> Int {
        guard start <= end, start >= 0, end < counts.count else { return Int.max }
        return counts[start...end].reduce(0, +)
    }

    private static func chapterSpan(_ start: Int, _ end: Int) -> String {
        start == end ? "\(start)" : "\(start)–\(end)"
    }

    private static func sittingTitle(book: BibleBook, start: Int, end: Int) -> String {
        if book.id == "PSA" {
            return psalmTitle(chapters: book.chapters, start: start, end: end)
        }
        let span = chapterSpan(start, end)
        if book.drName != book.commonName {
            return "\(book.drName) (\(book.commonName)) \(span)"
        }
        return "\(book.drName) \(span)"
    }

    private static func psalmTitle(chapters: [BibleChapter], start: Int, end: Int) -> String {
        let selected = chapters.filter { start <= $0.chapter && $0.chapter <= end }
        let labels = selected.map { $0.hebrewLabel ?? "\($0.chapter)" }
        if start == end {
            let label = labels.first ?? "\(start)"
            if label == "\(start)" {
                return "Psalm \(start)"
            }
            return "Psalm \(start) (\(label))"
        }
        if labels.allSatisfy({ Int($0) != nil }) {
            let numbers = labels.compactMap(Int.init)
            if numbers == Array(numbers[0]..<(numbers[0] + numbers.count)) {
                if numbers[0] == start, numbers[numbers.count - 1] == end {
                    return "Psalms \(chapterSpan(start, end))"
                }
                let hebrew = numbers[0] == numbers[numbers.count - 1]
                    ? "\(numbers[0])"
                    : "\(numbers[0])–\(numbers[numbers.count - 1])"
                return "Psalms \(chapterSpan(start, end)) (\(hebrew))"
            }
        }
        return "Psalms \(chapterSpan(start, end))"
    }
}
