# Journey curriculum (v1)

The app **does not bundle Catechism body text**. Days are ranges of official paragraph numbers. Taps open the matching English page on vatican.va (`ENG0015/__P*.HTM`).

## Chunking rule

Walk CCC **§§ 1–2865** in order, starting at the Prologue.

- Aim for about **six numbered paragraphs per day** (~five minutes).
- A Vatican HTML page with **eight or fewer** paragraphs stays as one day (one short article).
- Longer Vatican pages are split into sequential ~6-paragraph sittings that **share the same page URL** (paragraphs still live on that page; we never invent per-paragraph URLs). IntraText has no fragment for a CCC paragraph, so a sitting cannot open “only” §§ 2574–2579 as its own HTML file.
- The in-app reader tells the user the day’s range (for example **Read §§ 2574–2579**) and, on a shared page, dims the other numbered paragraphs and scrolls to the start of the sitting.
- Leftover days of 1–3 paragraphs merge into the next sitting when the combined length is at most 10.
- The landing URL is the Vatican page that contains the day’s **first** paragraph.

Paragraph → page codes come from Wikipedia’s
`Template:Cite_Catechism_of_the_Catholic_Church/TOC_lookup`
(stored in `vatican-page-map.json`). Curriculum sittings are `journey-curriculum.json`.

## Calendar

Day 1 is the calendar day onboarding completes. The next node appears when the local date rolls. Future days are not shown.
