//
//  CatechismSource.swift
//  Columna
//
//  Maps journey days and CCC parts to official vatican.va pages.
//  Never scrape or bundle Catechism body text.
//
//  Journey days use vatican-page-map.json (Wikipedia CCC TOC lookup:
//  paragraph → ENG0015 `__P{page}.HTM`). Pillars still use the index stub.
//

import Foundation

/// Official English Catechism pages hosted by the Holy See.
enum CatechismSource {
    static let englishArchive = URL(string: "https://www.vatican.va/archive/ENG0015/")!
    static let defaultPage = URL(string: "https://www.vatican.va/archive/ENG0015/_INDEX.HTM")!

    /// Day → Vatican page for that sitting’s first paragraph.
    static func url(forDay day: Int) -> URL {
        if let chunk = CatechismCatalog.day(day) {
            return vaticanPage(code: chunk.page)
        }
        return defaultPage
    }

    static func url(forParagraph paragraph: Int) -> URL {
        if let code = CatechismCatalog.pageCode(forParagraph: paragraph) {
            return vaticanPage(code: code)
        }
        return defaultPage
    }

    /// Pillars remain on the index until a topical map lands.
    static func url(for _: CatechismPart) -> URL {
        defaultPage
    }

    static func vaticanPage(code: String) -> URL {
        URL(string: "https://www.vatican.va/archive/ENG0015/__P\(code).HTM") ?? defaultPage
    }
}

/// Identifiable wrapper so SwiftUI can present the in-app reader as a page.
struct CatechismLink: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    var title: String? = nil
    var dayNumber: Int? = nil
    var sitting: SittingFocus? = nil

    /// Journey / sections reader for a curriculum day, including the paragraph range.
    static func reading(day number: Int, title: String? = nil) -> CatechismLink {
        let chunk = CatechismCatalog.day(number)
        return CatechismLink(
            url: CatechismSource.url(forDay: number),
            title: title ?? chunk?.title,
            dayNumber: number,
            sitting: SittingFocus.forDay(number)
        )
    }
}
