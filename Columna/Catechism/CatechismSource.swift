import Foundation

enum CatechismSource {
    static let englishArchive = URL(string: "https://www.vatican.va/archive/ENG0015/")!
    static let defaultPage = URL(string: "https://www.vatican.va/archive/ENG0015/_INDEX.HTM")!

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

    static func vaticanPage(code: String) -> URL {
        URL(string: "https://www.vatican.va/archive/ENG0015/__P\(code).HTM") ?? defaultPage
    }
}

struct CatechismLink: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    var title: String? = nil
    var dayNumber: Int? = nil
    var canonicalDay: Int? = nil
}
