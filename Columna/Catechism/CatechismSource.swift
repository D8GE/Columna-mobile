//
//  CatechismSource.swift
//  Columna
//
//  Maps journey days and CCC parts to official web pages.
//  v1 stubs every destination to one Vatican index URL so we never
//  scrape or bundle Catechism body text. Swap the helpers later for
//  real paragraph → page mapping.
//

import Foundation

/// Official English Catechism pages hosted by the Holy See.
enum CatechismSource {
    /// Stable English CCC table of contents.
    static let defaultPage = URL(string: "https://www.vatican.va/archive/ENG0015/_INDEX.HTM")!

    /// Placeholder day → page mapping. Replace with a real §§ landing later.
    static func url(forDay _: Int) -> URL {
        defaultPage
    }

    /// Placeholder part → page mapping. Replace with part-specific landings later.
    static func url(for _: CatechismPart) -> URL {
        defaultPage
    }
}

/// Identifiable wrapper so SwiftUI can present Safari from a sheet.
struct CatechismLink: Identifiable, Hashable {
    let id = UUID()
    let url: URL
}
