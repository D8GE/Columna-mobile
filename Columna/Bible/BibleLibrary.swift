import Foundation

struct DouayRheimsLibrary: Decodable, Equatable {
    let edition: String
    let source: String
    let sourceURL: String
    let sourceSHA256: String
    let license: String
    let psalmNumbering: String
    let bookCount: Int
    let chapterCount: Int
    let verseCount: Int
    let books: [BibleBook]
}

struct BibleBook: Decodable, Equatable, Identifiable {
    let id: String
    let order: Int
    let testament: String
    let drName: String
    let commonName: String
    let chapterCount: Int
    let verseCount: Int
    let chapters: [BibleChapter]

    func chapter(_ number: Int) -> BibleChapter? {
        guard number >= 1, number <= chapters.count, chapters[number - 1].chapter == number else {
            return chapters.first { $0.chapter == number }
        }
        return chapters[number - 1]
    }
}

struct BibleChapter: Decodable, Equatable {
    let chapter: Int
    let verseCount: Int
    let hebrewPsalm: Int?
    let hebrewLabel: String?
    let hebrewRanges: [HebrewVerseRange]?
    let verses: [BibleVerse]

    func verse(_ number: Int) -> BibleVerse? {
        guard number >= 1, number <= verses.count, verses[number - 1].verse == number else {
            return verses.first { $0.verse == number }
        }
        return verses[number - 1]
    }
}

struct HebrewVerseRange: Decodable, Equatable {
    let fromVerse: Int
    let toVerse: Int
    let hebrewPsalm: Int
    let hebrewFrom: Int?
    let hebrewTo: Int?
}

struct BibleVerse: Decodable, Equatable {
    let verse: Int
    let text: String
}

struct BiblePassage: Equatable {
    let reference: String
    let paragraphs: [String]
}

struct BibleBookSitting: Identifiable, Hashable {
    let day: Int
    var id: Int { day }
    let bookID: String
    let fromChapter: Int
    let toChapter: Int
    let title: String
    let chapterLabel: String
    let dayLabel: String

    init(day sitting: CurriculumDay) {
        self.day = sitting.day
        self.bookID = sitting.page
        self.fromChapter = sitting.from
        self.toChapter = sitting.to
        self.title = sitting.title
        self.dayLabel = "Day \(sitting.day)"
        if sitting.page == "PSA" {
            self.chapterLabel = sitting.title
        } else if sitting.from == sitting.to {
            self.chapterLabel = "Chapter \(sitting.from)"
        } else {
            self.chapterLabel = "Chapters \(sitting.from)\u{2013}\(sitting.to)"
        }
    }

    func isCompleted(relativeTo completedDay: Int) -> Bool {
        day <= completedDay
    }

    func isCurrent(availableDay: Int, completedDay: Int, totalDays: Int) -> Bool {
        completedDay < totalDays && day == availableDay
    }

    func isLocked(availableDay: Int, completedDay: Int, totalDays: Int) -> Bool {
        completedDay < totalDays && day > availableDay
    }
}

struct BibleBookOutline: Identifiable, Hashable {
    let id: String
    let testament: String
    let displayName: String
    let chapterCount: Int
    let chapterCountLabel: String
    let startDay: Int
    let endDay: Int
    let sittings: [BibleBookSitting]

    init(book: BibleBook, sittings: [BibleBookSitting]) {
        self.id = book.id
        self.testament = book.testament
        self.displayName = book.drName != book.commonName
            ? "\(book.drName) (\(book.commonName))"
            : book.drName
        self.chapterCount = book.chapterCount
        if book.id == "PSA" {
            self.chapterCountLabel = "\(book.chapterCount) psalms"
        } else {
            self.chapterCountLabel = book.chapterCount == 1
                ? "1 chapter"
                : "\(book.chapterCount) chapters"
        }
        self.startDay = sittings.first?.day ?? 1
        self.endDay = sittings.last?.day ?? self.startDay
        self.sittings = sittings
    }

    func contains(day: Int) -> Bool {
        (startDay...endDay).contains(day)
    }

    func isCompleted(relativeTo completedDay: Int) -> Bool {
        endDay <= completedDay
    }

    func containsCurrent(availableDay: Int, completedDay: Int, totalDays: Int) -> Bool {
        completedDay < totalDays && contains(day: availableDay)
    }

    func isLocked(availableDay: Int, completedDay: Int, totalDays: Int) -> Bool {
        completedDay < totalDays && startDay > availableDay
    }
}

struct BibleTestamentOutline: Identifiable, Hashable {
    let id: String
    let title: String
    let books: [BibleBookOutline]
}

enum BibleBundle {
    static func load<T: Decodable>(_ name: String) -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
            preconditionFailure("Missing \(name).json in the app bundle.")
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            preconditionFailure("Unable to decode \(name).json: \(error)")
        }
    }
}

enum BibleCatalog {
    /// Legacy 4-chapter plan kept for migration and golden-file tests.
    static let bundledCurriculum: JourneyCurriculumFile = BibleBundle.load("bible-curriculum")

    static var curriculum: JourneyCurriculumFile {
        let chapters = BibleChaptersPerDay.current()
        return JourneyCurriculumFile(
            chunkingRule: BibleCurriculumBuilder.chunkingRule(chaptersPerDay: chapters),
            days: days(chaptersPerDay: chapters)
        )
    }

    static var days: [CurriculumDay] {
        days(chaptersPerDay: BibleChaptersPerDay.current())
    }

    static func days(chaptersPerDay: Int) -> [CurriculumDay] {
        cachedPlan(chaptersPerDay: chaptersPerDay).days
    }

    static var bookOutlines: [BibleBookOutline] {
        bookOutlines(chaptersPerDay: BibleChaptersPerDay.current())
    }

    static func bookOutlines(chaptersPerDay: Int) -> [BibleBookOutline] {
        cachedPlan(chaptersPerDay: chaptersPerDay).books
    }

    static var testamentOutlines: [BibleTestamentOutline] {
        testamentOutlines(chaptersPerDay: BibleChaptersPerDay.current())
    }

    static func testamentOutlines(chaptersPerDay: Int) -> [BibleTestamentOutline] {
        cachedPlan(chaptersPerDay: chaptersPerDay).testaments
    }

    static func day(_ number: Int) -> CurriculumDay? {
        let plan = days
        guard number >= 1, number <= plan.count else { return nil }
        return plan[number - 1]
    }

    static func clearCache() {
        cache = nil
    }

    private struct CachedPlan {
        let chaptersPerDay: Int
        let days: [CurriculumDay]
        let books: [BibleBookOutline]
        let testaments: [BibleTestamentOutline]
    }

    private static var cache: CachedPlan?

    private static func cachedPlan(chaptersPerDay: Int) -> CachedPlan {
        let clamped = BibleChaptersPerDay.clamp(chaptersPerDay)
        if let cached = cache, cached.chaptersPerDay == clamped {
            return cached
        }
        let builtDays = BibleCurriculumBuilder.build(books: BibleText.books, chaptersPerDay: clamped)
        let builtBooks = buildBookOutlines(from: builtDays)
        let oldBooks = builtBooks.filter { $0.testament == "old" }
        let newBooks = builtBooks.filter { $0.testament == "new" }
        let builtTestaments = [
            BibleTestamentOutline(id: "old", title: "Old Testament", books: oldBooks),
            BibleTestamentOutline(id: "new", title: "New Testament", books: newBooks),
        ].filter { !$0.books.isEmpty }
        let plan = CachedPlan(
            chaptersPerDay: clamped,
            days: builtDays,
            books: builtBooks,
            testaments: builtTestaments
        )
        cache = plan
        return plan
    }

    private static func buildBookOutlines(from days: [CurriculumDay]) -> [BibleBookOutline] {
        var outlines: [BibleBookOutline] = []
        outlines.reserveCapacity(BibleText.books.count)

        var currentBookID: String?
        var currentSittings: [BibleBookSitting] = []

        func flushBook() {
            guard let bookID = currentBookID,
                  !currentSittings.isEmpty,
                  let book = BibleText.book(id: bookID) else {
                currentSittings.removeAll(keepingCapacity: true)
                return
            }
            outlines.append(BibleBookOutline(book: book, sittings: currentSittings))
            currentSittings.removeAll(keepingCapacity: true)
        }

        for day in days {
            if day.page != currentBookID {
                flushBook()
                currentBookID = day.page
            }
            currentSittings.append(BibleBookSitting(day: day))
        }
        flushBook()
        return outlines
    }
}

enum BibleText {
    static let library: DouayRheimsLibrary = BibleBundle.load("douay-rheims")
    private static let booksByID: [String: BibleBook] = Dictionary(
        uniqueKeysWithValues: library.books.map { ($0.id, $0) }
    )

    static var books: [BibleBook] { library.books }

    static func book(id: String) -> BibleBook? {
        booksByID[id]
    }

    static func passage(forDay dayNumber: Int) -> BiblePassage {
        guard let sitting = BibleCatalog.day(dayNumber), let book = book(id: sitting.page) else {
            return BiblePassage(
                reference: "Bible",
                paragraphs: ["This sitting is not in the bundled Douay-Rheims."]
            )
        }
        return passage(for: sitting, book: book)
    }

    static func passage(containingBook id: String, chapter: Int) -> BiblePassage? {
        guard let sitting = BibleCatalog.days.first(where: { day in
            day.page == id && (day.from...day.to).contains(chapter)
        }), let book = book(id: id) else {
            return nil
        }
        return passage(for: sitting, book: book)
    }

    static func passage(for sitting: CurriculumDay) -> BiblePassage {
        guard let book = book(id: sitting.page) else {
            return BiblePassage(
                reference: sitting.title,
                paragraphs: ["This sitting is not in the bundled Douay-Rheims."]
            )
        }
        return passage(for: sitting, book: book)
    }

    static func chapterHeading(book: BibleBook, chapter: BibleChapter) -> String {
        if book.id == "PSA" {
            if let label = chapter.hebrewLabel, label != String(chapter.chapter) {
                return "Psalm \(chapter.chapter) (\(label))"
            }
            return "Psalm \(chapter.chapter)"
        }
        return "\(book.drName) \(chapter.chapter)"
    }

    private static func passage(for sitting: CurriculumDay, book: BibleBook) -> BiblePassage {
        var paragraphs: [String] = []
        let severalChapters = sitting.from != sitting.to
        for number in sitting.from...sitting.to {
            guard let chapter = book.chapter(number) else { continue }
            if severalChapters {
                paragraphs.append(chapterHeading(book: book, chapter: chapter))
            }
            let openingHebrewPsalm = chapter.hebrewRanges?.first?.hebrewPsalm
            for verse in chapter.verses {
                if let openingHebrewPsalm,
                   let range = chapter.hebrewRanges?.first(where: { $0.fromVerse == verse.verse }),
                   range.hebrewPsalm != openingHebrewPsalm {
                    paragraphs.append(rangeHeading(chapter: chapter.chapter, range: range))
                }
                paragraphs.append("\(verse.verse) \(verse.text)")
            }
        }
        if paragraphs.isEmpty {
            paragraphs = ["This sitting has no verses."]
        }
        return BiblePassage(reference: sitting.title, paragraphs: paragraphs)
    }

    private static func rangeHeading(chapter: Int, range: HebrewVerseRange) -> String {
        if let hebrewFrom = range.hebrewFrom {
            return "Psalm \(chapter):\(range.fromVerse) (Psalm \(range.hebrewPsalm):\(hebrewFrom))"
        }
        return "Psalm \(chapter):\(range.fromVerse) (Psalm \(range.hebrewPsalm))"
    }
}
