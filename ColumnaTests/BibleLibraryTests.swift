//
//  BibleLibraryTests.swift
//  ColumnaTests
//
//  The bundled 1899 Douay-Rheims and the sitting plan that walks it.
//  Run on a Mac with Xcode:
//    xcodebuild test -scheme Columna -destination 'platform=iOS Simulator,name=iPhone 16'
//

import XCTest
@testable import Columna

@MainActor
final class BibleLibraryTests: XCTestCase {
    private let canon = [
        "GEN", "EXO", "LEV", "NUM", "DEU", "JOS", "JDG", "RUT",
        "1SA", "2SA", "1KI", "2KI", "1CH", "2CH", "EZR", "NEH",
        "TOB", "JDT", "EST", "JOB", "PSA", "PRO", "ECC", "SNG",
        "WIS", "SIR", "ISA", "JER", "LAM", "BAR", "EZK", "DAN",
        "HOS", "JOL", "AMO", "OBA", "JON", "MIC", "NAM", "HAB",
        "ZEP", "HAG", "ZEC", "MAL", "1MA", "2MA",
        "MAT", "MRK", "LUK", "JHN", "ACT", "ROM", "1CO", "2CO",
        "GAL", "EPH", "PHP", "COL", "1TH", "2TH", "1TI", "2TI",
        "TIT", "PHM", "HEB", "JAS", "1PE", "2PE", "1JN", "2JN",
        "3JN", "JUD", "REV",
    ]

    func testAllSeventyThreeBooksInCatholicOrder() {
        let books = BibleText.books
        XCTAssertEqual(books.map(\.id), canon)
        XCTAssertEqual(books.map(\.order), Array(1...73))
        XCTAssertEqual(books.filter { $0.testament == "old" }.map(\.id), Array(canon.prefix(46)))
        XCTAssertEqual(books.filter { $0.testament == "new" }.map(\.id), Array(canon.suffix(27)))
        XCTAssertEqual(BibleText.library.license, "Public Domain")
        XCTAssertEqual(BibleText.library.psalmNumbering, "vulgate")
        XCTAssertEqual(BibleText.library.bookCount, 73)
    }

    func testDouayRheimsNamesAndCommonNames() {
        func book(_ id: String) -> BibleBook {
            guard let book = BibleText.book(id: id) else {
                XCTFail("Missing \(id)")
                return BibleText.books[0]
            }
            return book
        }

        XCTAssertEqual(book("1SA").drName, "1 Kings")
        XCTAssertEqual(book("1SA").commonName, "1 Samuel")
        XCTAssertEqual(book("2SA").drName, "2 Kings")
        XCTAssertEqual(book("2SA").commonName, "2 Samuel")
        XCTAssertEqual(book("1KI").drName, "3 Kings")
        XCTAssertEqual(book("1KI").commonName, "1 Kings")
        XCTAssertEqual(book("2KI").drName, "4 Kings")
        XCTAssertEqual(book("2KI").commonName, "2 Kings")
        XCTAssertEqual(book("1CH").drName, "1 Paralipomenon")
        XCTAssertEqual(book("1CH").commonName, "1 Chronicles")
        XCTAssertEqual(book("2CH").drName, "2 Paralipomenon")
        XCTAssertEqual(book("2CH").commonName, "2 Chronicles")
        XCTAssertEqual(book("EZR").drName, "1 Esdras")
        XCTAssertEqual(book("EZR").commonName, "Ezra")
        XCTAssertEqual(book("NEH").drName, "2 Esdras")
        XCTAssertEqual(book("NEH").commonName, "Nehemiah")
        XCTAssertEqual(book("JOS").drName, "Josue")
        XCTAssertEqual(book("JOS").commonName, "Joshua")
        XCTAssertEqual(book("TOB").drName, "Tobias")
        XCTAssertEqual(book("TOB").commonName, "Tobit")
        XCTAssertEqual(book("SIR").drName, "Ecclesiasticus")
        XCTAssertEqual(book("SIR").commonName, "Sirach")
        XCTAssertEqual(book("SNG").drName, "Canticle of Canticles")
        XCTAssertEqual(book("SNG").commonName, "Song of Songs")
        XCTAssertEqual(book("HOS").drName, "Osee")
        XCTAssertEqual(book("HOS").commonName, "Hosea")
        XCTAssertEqual(book("OBA").drName, "Abdias")
        XCTAssertEqual(book("OBA").commonName, "Obadiah")
        XCTAssertEqual(book("MIC").drName, "Micheas")
        XCTAssertEqual(book("MIC").commonName, "Micah")
        XCTAssertEqual(book("ZEP").drName, "Sophonias")
        XCTAssertEqual(book("ZEP").commonName, "Zephaniah")
        XCTAssertEqual(book("HAG").drName, "Aggeus")
        XCTAssertEqual(book("HAG").commonName, "Haggai")
        XCTAssertEqual(book("REV").drName, "Apocalypse")
        XCTAssertEqual(book("REV").commonName, "Revelation")
    }

    func testChapterAndVerseCounts() {
        func book(_ id: String) -> BibleBook {
            guard let book = BibleText.book(id: id) else {
                XCTFail("Missing \(id)")
                return BibleText.books[0]
            }
            return book
        }

        XCTAssertEqual(BibleText.library.chapterCount, 1334)
        XCTAssertEqual(BibleText.library.verseCount, 35811)
        XCTAssertEqual(book("GEN").chapterCount, 50)
        XCTAssertEqual(book("DAN").chapterCount, 14)
        XCTAssertEqual(book("DAN").verseCount, 531)
        XCTAssertNotNil(book("DAN").chapter(13)?.verse(1))
        XCTAssertNotNil(book("DAN").chapter(14)?.verse(1))
        XCTAssertEqual(book("EST").chapterCount, 16)
        XCTAssertEqual(book("EST").verseCount, 275)
        XCTAssertNotNil(book("EST").chapter(11))
        XCTAssertEqual(book("PSA").chapterCount, 150)
        XCTAssertEqual(book("PSA").verseCount, 2530)
        XCTAssertEqual(book("BAR").chapterCount, 6)
        XCTAssertEqual(
            book("BAR").chapter(6)?.verse(1)?.text ?? "",
            "For the sins that you have committed before God, you shall be carried away captives into Babylon by Nabuchodonosor the king of Babylon."
        )
        XCTAssertEqual(book("MAL").chapterCount, 4)
        XCTAssertEqual(book("MAT").chapterCount, 28)
        XCTAssertEqual(book("REV").chapterCount, 22)
        XCTAssertEqual(book("SIR").chapterCount, 51)
        XCTAssertEqual(book("TOB").chapterCount, 14)

        for book in BibleText.books {
            XCTAssertEqual(book.chapterCount, book.chapters.count, book.id)
            XCTAssertEqual(
                book.verseCount,
                book.chapters.reduce(0) { $0 + $1.verseCount },
                book.id
            )
            XCTAssertEqual(book.chapters.map(\.chapter), Array(1...book.chapterCount), book.id)
        }
    }

    func testKnown1899Verses() {
        let expected: [(String, Int, Int, String)] = [
            ("JHN", 1, 1, "In the beginning was the Word, and the Word was with God, and the Word was God."),
            ("GEN", 1, 1, "In the beginning God created heaven, and earth."),
            ("PSA", 22, 1, "A psalm for David. The Lord ruleth me: and I shall want nothing."),
            ("MAT", 6, 9, "Thus therefore shall you pray: Our Father who art in heaven, hallowed be thy name."),
            ("LUK", 1, 28, "And the angel being come in, said unto her: Hail, full of grace, the Lord is with thee: blessed art thou among women."),
            ("TOB", 12, 12, "When thou didst pray with tears, and didst bury the dead, and didst leave thy dinner, and hide the dead by day in thy house, and bury them by night, I offered thy prayer to the Lord."),
            ("WIS", 3, 1, "But the souls of the just are in the hand of God, and the torment of death shall not touch them."),
            ("2MA", 12, 46, "It is therefore a holy and wholesome thought to pray for the dead, that they may be loosed from sins."),
            ("SIR", 1, 1, "All wisdom is from the Lord God, and hath been always with him, and is before all time."),
            ("DAN", 13, 1, "Now there was a man that dwelt in Babylon, and his name was Joakim:"),
            ("ROM", 8, 28, "And we know that to them that love God, all things work together unto good, to such as, according to his purpose, are called to be saints."),
            ("REV", 22, 21, "The grace of our Lord Jesus Christ be with you all. Amen."),
        ]
        for (bookID, chapter, verse, text) in expected {
            XCTAssertEqual(
                BibleText.book(id: bookID)?.chapter(chapter)?.verse(verse)?.text ?? "",
                text,
                "\(bookID) \(chapter):\(verse)"
            )
        }
        let shepherd = BibleText.book(id: "PSA")?.chapter(22)?.verse(1)?.text ?? ""
        XCTAssertTrue(shepherd.contains("The Lord ruleth me"))
    }

    func testNoStrayUSFMMarkers() {
        for book in BibleText.books {
            for chapter in book.chapters {
                for verse in chapter.verses {
                    let where_ = "\(book.id) \(chapter.chapter):\(verse.verse)"
                    XCTAssertFalse(verse.text.contains("\\"), where_)
                    XCTAssertFalse(verse.text.contains("|"), where_)
                    XCTAssertFalse(verse.text.contains("strong="), where_)
                    XCTAssertFalse(verse.text.contains("\\w"), where_)
                    XCTAssertFalse(verse.text.isEmpty, where_)
                }
            }
        }
    }

    func testPsalmHebrewNumbers() {
        func psalm(_ number: Int) -> BibleChapter {
            guard let chapter = BibleText.book(id: "PSA")?.chapter(number) else {
                XCTFail("Missing psalm \(number)")
                return BibleText.books[0].chapters[0]
            }
            return chapter
        }

        XCTAssertEqual(psalm(22).hebrewPsalm ?? 0, 23)
        XCTAssertEqual(psalm(22).hebrewLabel ?? "", "23")
        XCTAssertNil(psalm(22).hebrewRanges)

        XCTAssertEqual(psalm(1).hebrewPsalm ?? 0, 1)
        XCTAssertEqual(psalm(8).hebrewPsalm ?? 0, 8)
        XCTAssertEqual(psalm(10).hebrewPsalm ?? 0, 11)
        XCTAssertEqual(psalm(112).hebrewPsalm ?? 0, 113)
        XCTAssertEqual(psalm(116).hebrewPsalm ?? 0, 117)
        XCTAssertEqual(psalm(145).hebrewPsalm ?? 0, 146)
        XCTAssertEqual(psalm(148).hebrewPsalm ?? 0, 148)
        XCTAssertEqual(psalm(150).hebrewPsalm ?? 0, 150)

        let nine = psalm(9)
        XCTAssertEqual(nine.hebrewLabel ?? "", "9\u{2013}10")
        XCTAssertEqual(nine.hebrewRanges?.map(\.hebrewPsalm) ?? [], [9, 9, 10])
        XCTAssertEqual(nine.hebrewRanges?.map(\.fromVerse) ?? [], [1, 2, 22])
        XCTAssertNil(nine.hebrewRanges?.first?.hebrewFrom)
        XCTAssertEqual(nine.hebrewRanges?.last?.hebrewFrom ?? 0, 1)
        XCTAssertEqual(nine.hebrewRanges?.last?.hebrewTo ?? 0, 18)

        XCTAssertEqual(psalm(113).hebrewLabel ?? "", "114\u{2013}115")
        XCTAssertEqual(psalm(113).hebrewRanges?.map(\.hebrewPsalm) ?? [], [114, 115])
        XCTAssertEqual(psalm(113).hebrewRanges?.last?.fromVerse ?? 0, 9)

        XCTAssertEqual(psalm(114).hebrewLabel ?? "", "116:1\u{2013}9")
        XCTAssertEqual(psalm(114).hebrewRanges?.first?.hebrewFrom ?? 0, 1)
        XCTAssertEqual(psalm(114).hebrewRanges?.first?.hebrewTo ?? 0, 9)

        XCTAssertEqual(psalm(115).hebrewLabel ?? "", "116:10\u{2013}19")
        XCTAssertEqual(psalm(115).hebrewRanges?.first?.hebrewFrom ?? 0, 10)
        XCTAssertEqual(psalm(115).hebrewRanges?.first?.hebrewTo ?? 0, 19)

        XCTAssertEqual(psalm(146).hebrewLabel ?? "", "147:1\u{2013}11")
        XCTAssertEqual(psalm(147).hebrewLabel ?? "", "147:12\u{2013}20")
        XCTAssertEqual(psalm(118).hebrewPsalm ?? 0, 119)
        XCTAssertEqual(psalm(118).verseCount, 176)

        let shepherd = BibleText.passage(containingBook: "PSA", chapter: 22)
        let shepherdText = ([shepherd?.reference ?? ""] + (shepherd?.paragraphs ?? [])).joined(separator: "\n")
        XCTAssertTrue(shepherdText.contains("Psalm 22 (23)"))
        XCTAssertTrue(shepherdText.contains("The Lord ruleth me: and I shall want nothing."))

        let split = BibleText.passage(containingBook: "PSA", chapter: 9)
        XCTAssertTrue(split?.paragraphs.contains("Psalm 9 (9\u{2013}10)") == true)
        XCTAssertTrue(split?.paragraphs.contains("Psalm 9:22 (Psalm 10:1)") == true)

        let merged = BibleText.passage(containingBook: "PSA", chapter: 113)
        XCTAssertTrue(merged?.paragraphs.contains("Psalm 113 (114\u{2013}115)") == true)
        XCTAssertTrue(merged?.paragraphs.contains("Psalm 113:9 (Psalm 115:1)") == true)

        let alone = BibleText.passage(containingBook: "PSA", chapter: 118)
        XCTAssertEqual(alone?.reference ?? "", "Psalm 118 (119)")
    }

    func testCurriculumCoversEveryChapterOnce() throws {
        let days = BibleCatalog.days
        XCTAssertEqual(days.count, 374)
        XCTAssertFalse(BibleCatalog.curriculum.chunkingRule.isEmpty)
        XCTAssertEqual(Set(BibleCatalog.curriculum.days.map(\.day)), Set(1...374))

        var seen = Set<String>()
        var previousOrder = 0
        for (index, day) in days.enumerated() {
            XCTAssertEqual(day.day, index + 1)
            XCTAssertEqual(day.canonicalDay, day.day)
            XCTAssertLessThanOrEqual(day.paragraphCount, 4)
            XCTAssertGreaterThan(day.paragraphCount, 0)
            XCTAssertEqual(day.paragraphCount, day.to - day.from + 1)
            guard let book = BibleText.book(id: day.page) else {
                XCTFail("Day \(day.day) names unknown book \(day.page)")
                continue
            }
            XCTAssertGreaterThanOrEqual(book.order, previousOrder)
            previousOrder = book.order
            XCTAssertEqual(day.part, book.drName)
            for chapter in day.from...day.to {
                let key = "\(book.id):\(chapter)"
                XCTAssertTrue(seen.insert(key).inserted, "Repeated \(key)")
                XCTAssertNotNil(book.chapter(chapter), key)
            }
        }

        for book in BibleText.books {
            for chapter in book.chapters {
                XCTAssertTrue(seen.contains("\(book.id):\(chapter.chapter)"))
            }
        }
        XCTAssertEqual(seen.count, BibleText.library.chapterCount)

        let opening = BibleText.passage(forDay: 1)
        XCTAssertEqual(opening.reference, "Genesis 1\u{2013}4")
        XCTAssertTrue(opening.paragraphs.contains("Genesis 1"))
        XCTAssertTrue(opening.paragraphs.contains("1 In the beginning God created heaven, and earth."))
        XCTAssertTrue(opening.paragraphs.contains("Genesis 4"))
    }

    func testBibleCourseUsesTheBiblePlanNotTheCatechism() {
        let defaults = isolatedDefaults()
        XCTAssertEqual(BibleCatalog.days.count, 374)
        XCTAssertNotEqual(BibleCatalog.days.count, CatechismCatalog.days.count)

        defaults.set(500, forKey: BibleCourse.completedDayKey)
        XCTAssertEqual(BibleCourse.completedDay(in: defaults), 374)

        defaults.set(0, forKey: BibleCourse.completedDayKey)
        BibleCourse.recordDayCompletion(1, defaults: defaults)
        XCTAssertTrue(BibleCourse.isComplete(day: 1, defaults: defaults))
        BibleCourse.recordDayCompletion(374, defaults: defaults)
        XCTAssertEqual(BibleCourse.completedDay(in: defaults), 1)
        XCTAssertEqual(
            BibleCourse.sourceURL(forDay: 1).absoluteString,
            "columna://bible/GEN/1-4"
        )
    }

    func testCatechismPathStillOpensOnThePrologue() {
        let path = JourneyDay.visiblePath(completedDay: 0)
        XCTAssertEqual(path.count, 4)
        XCTAssertEqual(path.map(\.part), Array(repeating: "Prologue", count: 4))
        XCTAssertEqual(path.first?.number ?? 0, 1)
    }

    func testVisiblePathFollowsTheCatalogItIsGiven() {
        let catalog = [
            sitting(1, "GEN", 1, 3, "Genesis 1–3", "Genesis"),
            sitting(2, "GEN", 4, 6, "Genesis 4–6", "Genesis"),
            sitting(3, "EXO", 1, 4, "Exodus 1–4", "Exodus"),
        ]
        let genesis = JourneyDay.visiblePath(completedDay: 0, catalog: catalog)
        XCTAssertEqual(genesis.map(\.number), [1, 2])
        XCTAssertEqual(genesis.map(\.title), ["Genesis 1–3", "Genesis 4–6"])
        let exodus = JourneyDay.visiblePath(completedDay: 2, catalog: catalog)
        XCTAssertEqual(exodus.map(\.number), [3])
        XCTAssertEqual(exodus.first?.title ?? "", "Exodus 1–4")
    }

    private func sitting(
        _ day: Int,
        _ page: String,
        _ from: Int,
        _ to: Int,
        _ title: String,
        _ part: String
    ) -> CurriculumDay {
        CurriculumDay(
            day: day,
            canonicalDay: day,
            from: from,
            to: to,
            page: page,
            title: title,
            part: part,
            paragraphCount: to - from + 1
        )
    }

    private func isolatedDefaults() -> UserDefaults {
        let name = "BibleLibraryTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }
}
