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
        let days = BibleCatalog.days(chaptersPerDay: 4)
        XCTAssertEqual(days.count, 374)
        XCTAssertFalse(BibleCurriculumBuilder.chunkingRule(chaptersPerDay: 4).isEmpty)
        XCTAssertEqual(Set(days.map(\.day)), Set(1...374))

        let bundled = BibleCatalog.bundledCurriculum.days
        XCTAssertEqual(days.count, bundled.count)
        for (built, legacy) in zip(days, bundled) {
            XCTAssertEqual(built.page, legacy.page)
            XCTAssertEqual(built.from, legacy.from)
            XCTAssertEqual(built.to, legacy.to)
            XCTAssertEqual(built.title, legacy.title)
            XCTAssertEqual(built.part, legacy.part)
            XCTAssertEqual(built.paragraphCount, legacy.paragraphCount)
        }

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

        XCTAssertEqual(days[0].title, "Genesis 1\u{2013}4")
        let opening = BibleText.passage(for: days[0])
        XCTAssertEqual(opening.reference, "Genesis 1\u{2013}4")
        XCTAssertTrue(opening.paragraphs.contains("Genesis 1"))
        XCTAssertTrue(opening.paragraphs.contains("1 In the beginning God created heaven, and earth."))
        XCTAssertTrue(opening.paragraphs.contains("Genesis 4"))
    }

    func testCurriculumPacksOneThroughFiveChaptersPerDay() {
        let expectedCounts = [1: 1334, 2: 685, 3: 477, 4: 374, 5: 330]
        for chapters in BibleChaptersPerDay.range {
            let days = BibleCatalog.days(chaptersPerDay: chapters)
            XCTAssertEqual(days.count, expectedCounts[chapters], "chapters \(chapters)")
            XCTAssertEqual(days.map(\.paragraphCount).max(), chapters)
            XCTAssertEqual(days.first?.from, 1)
            XCTAssertEqual(days.first?.page, "GEN")

            var seen = Set<String>()
            for day in days {
                XCTAssertLessThanOrEqual(day.paragraphCount, chapters)
                XCTAssertEqual(day.paragraphCount, day.to - day.from + 1)
                for chapter in day.from...day.to {
                    XCTAssertTrue(seen.insert("\(day.page):\(chapter)").inserted)
                }
            }
            XCTAssertEqual(seen.count, BibleText.library.chapterCount)
        }
    }

    func testBibleCourseUsesTheBiblePlanNotTheCatechism() {
        let defaults = isolatedDefaults()
        BibleChaptersPerDay.set(4, in: defaults)
        let plan = BibleCatalog.days(chaptersPerDay: 4)
        XCTAssertEqual(plan.count, 374)
        XCTAssertNotEqual(plan.count, CatechismCatalog.days.count)

        defaults.set(500, forKey: BibleCourse.completedDayKey)
        XCTAssertEqual(BibleCourse.completedDay(in: defaults), 374)
        XCTAssertEqual(BibleCourse.frontier(in: defaults)?.storageValue, "REV:22")

        BibleCourse.reset(in: defaults)
        BibleChaptersPerDay.set(4, in: defaults)
        BibleCourse.recordDayCompletion(1, defaults: defaults)
        XCTAssertTrue(BibleCourse.isComplete(day: 1, defaults: defaults))
        XCTAssertEqual(BibleCourse.frontier(in: defaults)?.storageValue, "GEN:4")
        BibleCourse.recordDayCompletion(374, defaults: defaults)
        XCTAssertEqual(BibleCourse.completedDay(in: defaults), 1)
        let expectedEndChapter = BibleChaptersPerDay.current()
        XCTAssertEqual(
            BibleCourse.sourceURL(forDay: 1).absoluteString,
            "columna://bible/GEN/1-\(expectedEndChapter)"
        )
    }

    func testDefaultBibleChaptersPerDayIsThree() {
        let defaults = isolatedDefaults()
        XCTAssertEqual(BibleChaptersPerDay.defaultValue, 3)
        XCTAssertEqual(BibleChaptersPerDay.current(in: defaults), 3)
    }

    func testChangingChaptersPerDayKeepsChapterFrontier() {
        let defaults = isolatedDefaults()
        BibleChaptersPerDay.set(4, in: defaults)
        for day in 1...3 {
            BibleCourse.recordDayCompletion(day, defaults: defaults)
        }
        XCTAssertEqual(BibleCourse.completedDay(in: defaults), 3)
        XCTAssertEqual(BibleCourse.frontier(in: defaults)?.storageValue, "GEN:12")

        BibleCourse.setChaptersPerDay(1, in: defaults)
        XCTAssertEqual(BibleChaptersPerDay.current(in: defaults), 1)
        XCTAssertEqual(BibleCourse.frontier(in: defaults)?.storageValue, "GEN:12")
        XCTAssertEqual(BibleCourse.completedDay(in: defaults), 12)

        BibleCourse.setChaptersPerDay(5, in: defaults)
        XCTAssertEqual(BibleCourse.frontier(in: defaults)?.storageValue, "GEN:12")
        // 5-chapter sittings end at 5, 10, 15… — chapter 12 finishes through day 2 only.
        XCTAssertEqual(BibleCourse.completedDay(in: defaults), 2)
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

    func testBibleBookAndTestamentOutlinesCoverAllBooksAndChapters() {
        for chapters in BibleChaptersPerDay.range {
            let testaments = BibleCatalog.testamentOutlines(chaptersPerDay: chapters)
            XCTAssertEqual(testaments.map(\.id), ["old", "new"])
            XCTAssertEqual(testaments[0].title, "Old Testament")
            XCTAssertEqual(testaments[1].title, "New Testament")
            XCTAssertEqual(testaments[0].books.count, 46)
            XCTAssertEqual(testaments[1].books.count, 27)

            let books = BibleCatalog.bookOutlines(chaptersPerDay: chapters)
            XCTAssertEqual(books.map(\.id), canon)
            XCTAssertEqual(books, testaments[0].books + testaments[1].books)

            let totalSittings = books.reduce(0) { $0 + $1.sittings.count }
            XCTAssertEqual(totalSittings, BibleCatalog.days(chaptersPerDay: chapters).count)

            let totalChapters = books.reduce(0) { partial, book in
                partial + book.sittings.reduce(0) { $0 + ($1.toChapter - $1.fromChapter + 1) }
            }
            XCTAssertEqual(totalChapters, BibleText.library.chapterCount)
        }
    }

    func testBibleOutlineDisplayNamesAndChapterLabels() {
        let booksThree = BibleCatalog.bookOutlines(chaptersPerDay: 3)
        let genesis = booksThree.first { $0.id == "GEN" }
        XCTAssertEqual(genesis?.displayName, "Genesis")
        XCTAssertEqual(genesis?.chapterCountLabel, "50 chapters")
        XCTAssertEqual(genesis?.sittings.first?.chapterLabel, "Chapters 1\u{2013}3")
        XCTAssertEqual(genesis?.sittings.first?.dayLabel, "Day 1")

        let firstSamuel = booksThree.first { $0.id == "1SA" }
        XCTAssertEqual(firstSamuel?.displayName, "1 Kings (1 Samuel)")

        let revelation = booksThree.first { $0.id == "REV" }
        XCTAssertEqual(revelation?.displayName, "Apocalypse (Revelation)")

        let obadiah = booksThree.first { $0.id == "OBA" }
        XCTAssertEqual(obadiah?.chapterCountLabel, "1 chapter")
        XCTAssertEqual(obadiah?.sittings.first?.chapterLabel, "Chapter 1")

        let booksOne = BibleCatalog.bookOutlines(chaptersPerDay: 1)
        let psalms = booksOne.first { $0.id == "PSA" }
        XCTAssertEqual(psalms?.chapterCountLabel, "150 psalms")
        XCTAssertEqual(psalms?.sittings.count, 150)
        XCTAssertEqual(psalms?.sittings[21].chapterLabel, "Psalm 22 (23)")
    }

    func testBibleOutlineProgressStatusHelpers() {
        let books = BibleCatalog.bookOutlines(chaptersPerDay: 3)
        let totalDays = BibleCatalog.days(chaptersPerDay: 3).count
        let genesis = books[0]
        let exodus = books[1]

        // Before completing anything: day 1 in Genesis is current, Exodus is locked.
        XCTAssertTrue(genesis.containsCurrent(availableDay: 1, completedDay: 0, totalDays: totalDays))
        XCTAssertFalse(genesis.isCompleted(relativeTo: 0))
        XCTAssertFalse(genesis.isLocked(availableDay: 1, completedDay: 0, totalDays: totalDays))
        XCTAssertTrue(exodus.isLocked(availableDay: 1, completedDay: 0, totalDays: totalDays))

        let firstSitting = genesis.sittings[0]
        let secondSitting = genesis.sittings[1]
        XCTAssertTrue(firstSitting.isCurrent(availableDay: 1, completedDay: 0, totalDays: totalDays))
        XCTAssertFalse(firstSitting.isLocked(availableDay: 1, completedDay: 0, totalDays: totalDays))
        XCTAssertFalse(firstSitting.isCompleted(relativeTo: 0))
        XCTAssertTrue(secondSitting.isLocked(availableDay: 1, completedDay: 0, totalDays: totalDays))

        // After finishing Genesis: Genesis is completed, Exodus is current.
        let completedAfterGenesis = genesis.endDay
        let availableInExodus = completedAfterGenesis + 1
        XCTAssertTrue(genesis.isCompleted(relativeTo: completedAfterGenesis))
        XCTAssertFalse(genesis.containsCurrent(availableDay: availableInExodus, completedDay: completedAfterGenesis, totalDays: totalDays))
        XCTAssertTrue(exodus.containsCurrent(availableDay: availableInExodus, completedDay: completedAfterGenesis, totalDays: totalDays))
        XCTAssertFalse(exodus.isLocked(availableDay: availableInExodus, completedDay: completedAfterGenesis, totalDays: totalDays))

        // After completing the entire Bible: nothing is locked or current.
        let lastBook = books[books.count - 1]
        let lastSitting = lastBook.sittings[lastBook.sittings.count - 1]
        XCTAssertTrue(lastBook.isCompleted(relativeTo: totalDays))
        XCTAssertFalse(lastBook.isLocked(availableDay: totalDays, completedDay: totalDays, totalDays: totalDays))
        XCTAssertFalse(lastBook.containsCurrent(availableDay: totalDays, completedDay: totalDays, totalDays: totalDays))
        XCTAssertTrue(lastSitting.isCompleted(relativeTo: totalDays))
        XCTAssertFalse(lastSitting.isLocked(availableDay: totalDays, completedDay: totalDays, totalDays: totalDays))
        XCTAssertFalse(lastSitting.isCurrent(availableDay: totalDays, completedDay: totalDays, totalDays: totalDays))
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
