# Douay-Rheims bundle

The app ships the **1899 Challoner Douay-Rheims** (American edition) for offline reading. The text is public domain. This is not the Original 1582/1609 Douay-Rheims, and it is not a modern typeset edition (Baronius, TAN, or von Peters).

## Files

| File | Role |
|---|---|
| `douay-rheims.json` | All 73 books, chapter and verse text, book metadata, Vulgate psalm numbers with Hebrew equivalents |
| `bible-curriculum.json` | Daily sittings. Same keys as `journey-curriculum.json` |

Both files sit in the `Columna` folder. That folder is the app target's `PBXFileSystemSynchronizedRootGroup`, so Xcode copies the JSON into the app bundle as resources. They are not listed again as `PBXBuildFile` entries; a second copy would collide with the synchronized group.

## Provenance

- **Edition:** The Holy Bible in English, Douay-Rheims American Edition of 1899, translated from the Latin Vulgate (Challoner revision).
- **Source:** [eBible.org engDRA USFM](https://ebible.org/Scriptures/engDRA_usfm.zip). eBible's `copr.htm` marks it Public Domain. The zip used for this build is SHA-256 `e781c52707fa949aabd74865d81a3c13e27a6fb22de0cafa8ea5d4e42929d744`. eBible dates the source files 3 Nov 2022 and regenerated the package 17 Oct 2026.
- **What was removed:** Strong's `\w word|strong="…"\w*` markup, and any other USFM character markers. Footnotes are not present in this USFM. Chapter and verse numbers are kept.
- **Psalm numbers:** Vulgate, as printed in the 1899 text. Psalm 22 is "The Lord ruleth me" (Hebrew 23). Split and merged psalms carry verse ranges: 9/10, 113/114–115, 114–115/116, 146–147/147.
- **Not used:** bible-api.com (66 books, and it renumbers the psalms) and the Original 1582/1609 text.

## Regenerate

From the repo root, with network access the first time:

```sh
python3 scripts/build_douay_rheims.py
```

The script downloads the zip into `scripts/.cache/` (not committed), writes these two JSON files, and checks book order, chapter counts, the spot verses, leftover USFM markers, and that the plan covers every chapter once.

```sh
python3 scripts/build_douay_rheims.py --check-only
python3 scripts/build_douay_rheims.py --zip /path/to/engDRA_usfm.zip
```

## Sitting plan

374 sittings, about a year (average 3.57 chapters a day, median about 99 verses).

- At most 4 chapters, and never across a book boundary. The Journey path shows one book at a time because `part` is the Douay-Rheims book name.
- A sitting closes before it would pass 160 verses, so a run of long chapters is shorter than four.
- A chapter of 150 or more verses is its own day. In this edition that is only Psalm 118 (176 verses, Hebrew 119).
- A one-chapter tail is folded back when both resulting sittings still fit the caps.
- `from` / `to` are chapter numbers. `page` is the USFM book id (`GEN`, `1KI`, `PSA`, `REV`). `paragraphCount` is how many chapters the sitting holds. `title` uses the Douay-Rheims name, with the common name in parentheses when they differ (`3 Kings (1 Kings) 1–4`, `Psalm 22 (23)`).

JSON rather than SQLite: the Catechism plan is already JSON decoded by `JSONDecoder`, the reader opens one sitting at a time, and there is no database stack in the app.
