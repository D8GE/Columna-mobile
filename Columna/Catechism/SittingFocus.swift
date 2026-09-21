//
//  SittingFocus.swift
//  Columna
//
//  A journey day is a paragraph range. Longer vatican.va HTML pages host
//  several sittings at the same URL — there is no per-paragraph page to open.
//  This type is the range plus a script that finds those numbered paragraphs
//  in the live DOM (no CCC body text is stored).
//

import Foundation

struct SittingFocus: Equatable, Hashable {
    let startParagraph: Int
    let endParagraph: Int
    let pageStart: Int
    let pageEnd: Int
    /// 1-based index among curriculum days that share this Vatican page.
    let sittingIndex: Int
    let sittingCount: Int

    var rangeLabel: String {
        if startParagraph == endParagraph { return "§ \(startParagraph)" }
        return "§§ \(startParagraph)–\(endParagraph)"
    }

    /// True when this sitting is only part of the HTML page the reader opens.
    var needsPageGuidance: Bool {
        let clippedStart = max(startParagraph, pageStart)
        let clippedEnd = min(endParagraph, pageEnd)
        guard clippedStart <= clippedEnd else { return false }
        return sittingCount > 1 || clippedStart > pageStart || clippedEnd < pageEnd
    }

    var pagePartLabel: String? {
        guard sittingCount > 1 else { return nil }
        return "Sitting \(sittingIndex) of \(sittingCount) on this page"
    }

    var instruction: String {
        if let pagePartLabel {
            return "Read \(rangeLabel) · \(pagePartLabel.lowercased())"
        }
        return "Read \(rangeLabel) on this page"
    }

    static func forDay(_ number: Int) -> SittingFocus? {
        guard let day = CatechismCatalog.day(number) else { return nil }
        let siblings = CatechismCatalog.days.filter { $0.page == day.page }
        let index = (siblings.firstIndex { $0.day == day.day } ?? 0) + 1
        let page = CatechismCatalog.pageMap.ranges.first { $0.page == day.page }
        return SittingFocus(
            startParagraph: day.from,
            endParagraph: day.to,
            pageStart: page?.from ?? day.from,
            pageEnd: page?.to ?? day.to,
            sittingIndex: index,
            sittingCount: max(siblings.count, 1)
        )
    }

    /// Marks in-range CCC paragraphs and dims the rest of the article.
    /// Numbers are read from the Vatican page; only the sitting integers are
    /// interpolated into the script.
    var highlightScript: String {
        """
        (function () {
          var from = \(startParagraph);
          var to = \(endParagraph);
          var pageFrom = \(pageStart);
          var pageTo = \(pageEnd);
          var nodes = document.querySelectorAll('p.MsoNormal');
          if (!nodes || !nodes.length) { return false; }

          function leadingNumber(el) {
            var text = (el.textContent || '').replace(/\\u00a0/g, ' ').replace(/\\s+/g, ' ').trim();
            var match = text.match(/^(\\d{1,4})\\b/);
            if (!match) { return null; }
            var n = parseInt(match[1], 10);
            if (n < pageFrom || n > pageTo) { return null; }
            return n;
          }

          var items = [];
          for (var i = 0; i < nodes.length; i++) {
            items.push({ el: nodes[i], n: leadingNumber(nodes[i]), inherited: null });
          }

          var next = null;
          for (var j = items.length - 1; j >= 0; j--) {
            if (items[j].n !== null) { next = items[j].n; }
            else { items[j].inherited = next; }
          }

          var first = null;
          for (var k = 0; k < items.length; k++) {
            var n = items[k].n !== null ? items[k].n : items[k].inherited;
            if (n === null) { continue; }
            var el = items[k].el;
            if (n >= from && n <= to) {
              el.style.opacity = '1';
              el.style.backgroundColor = 'rgba(199, 148, 82, 0.18)';
              el.style.boxShadow = 'inset 4px 0 0 #9e6b33';
              if (!first && items[k].n !== null) { first = el; }
            } else {
              el.style.opacity = '0.34';
              el.style.backgroundColor = 'transparent';
              el.style.boxShadow = 'none';
            }
          }

          if (first && from > pageFrom) {
            first.scrollIntoView({ block: 'start', inline: 'nearest' });
          }
          return !!first;
        })();
        """
    }
}
