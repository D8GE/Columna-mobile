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
        let clamped = BibleChaptersPerDay.clamp(chaptersPerDay)
        if let cached = cache, cached.chaptersPerDay == clamped {
            return cached.days
        }
        let built = BibleCurriculumBuilder.build(books: BibleText.books, chaptersPerDay: clamped)
        cache = (clamped, built)
        return built
    }

    static func day(_ number: Int) -> CurriculumDay? {
        let plan = days
        guard number >= 1, number <= plan.count else { return nil }
        return plan[number - 1]
    }

    static func clearCache() {
        cache = nil
    }

    private static var cache: (chaptersPerDay: Int, days: [CurriculumDay])?
}

enum BibleText {
    static let library: DouayRheimsLibrary = BibleBundle.load("douay-rheims")

    static var books: [BibleBook] { library.books }

    static func book(id: String) -> BibleBook? {
        library.books.first { $0.id == id }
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
