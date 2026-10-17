#!/usr/bin/env python3
"""Build the bundled Douay-Rheims text and the Bible sitting plan.

Downloads the eBible.org engDRA USFM (1899 Challoner Douay-Rheims, public
domain, 73 books), strips Strong's markup, and writes:

  Columna/Bible/douay-rheims.json
  Columna/Bible/bible-curriculum.json

Usage (from the repo root):

  python3 scripts/build_douay_rheims.py
  python3 scripts/build_douay_rheims.py --zip scripts/.cache/engDRA_usfm.zip
  python3 scripts/build_douay_rheims.py --check-only
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "Columna" / "Bible"
TEXT_PATH = OUT_DIR / "douay-rheims.json"
PLAN_PATH = OUT_DIR / "bible-curriculum.json"
CACHE_DIR = ROOT / "scripts" / ".cache"
DEFAULT_ZIP = CACHE_DIR / "engDRA_usfm.zip"
SOURCE_URL = "https://ebible.org/Scriptures/engDRA_usfm.zip"

# Catholic canonical order. eBible's zip numbers the deuterocanon after the
# prophets; the plan and the book list follow the Douay-Rheims order instead.
# dr_name is the Challoner name. common_name is the name most readers expect.
BOOKS: list[tuple[str, str, str, str]] = [
    ("GEN", "Genesis", "Genesis", "old"),
    ("EXO", "Exodus", "Exodus", "old"),
    ("LEV", "Leviticus", "Leviticus", "old"),
    ("NUM", "Numbers", "Numbers", "old"),
    ("DEU", "Deuteronomy", "Deuteronomy", "old"),
    ("JOS", "Josue", "Joshua", "old"),
    ("JDG", "Judges", "Judges", "old"),
    ("RUT", "Ruth", "Ruth", "old"),
    ("1SA", "1 Kings", "1 Samuel", "old"),
    ("2SA", "2 Kings", "2 Samuel", "old"),
    ("1KI", "3 Kings", "1 Kings", "old"),
    ("2KI", "4 Kings", "2 Kings", "old"),
    ("1CH", "1 Paralipomenon", "1 Chronicles", "old"),
    ("2CH", "2 Paralipomenon", "2 Chronicles", "old"),
    ("EZR", "1 Esdras", "Ezra", "old"),
    ("NEH", "2 Esdras", "Nehemiah", "old"),
    ("TOB", "Tobias", "Tobit", "old"),
    ("JDT", "Judith", "Judith", "old"),
    ("EST", "Esther", "Esther", "old"),
    ("JOB", "Job", "Job", "old"),
    ("PSA", "Psalms", "Psalms", "old"),
    ("PRO", "Proverbs", "Proverbs", "old"),
    ("ECC", "Ecclesiastes", "Ecclesiastes", "old"),
    ("SNG", "Canticle of Canticles", "Song of Songs", "old"),
    ("WIS", "Wisdom", "Wisdom", "old"),
    ("SIR", "Ecclesiasticus", "Sirach", "old"),
    ("ISA", "Isaias", "Isaiah", "old"),
    ("JER", "Jeremias", "Jeremiah", "old"),
    ("LAM", "Lamentations", "Lamentations", "old"),
    ("BAR", "Baruch", "Baruch", "old"),
    ("EZK", "Ezechiel", "Ezekiel", "old"),
    ("DAN", "Daniel", "Daniel", "old"),
    ("HOS", "Osee", "Hosea", "old"),
    ("JOL", "Joel", "Joel", "old"),
    ("AMO", "Amos", "Amos", "old"),
    ("OBA", "Abdias", "Obadiah", "old"),
    ("JON", "Jonas", "Jonah", "old"),
    ("MIC", "Micheas", "Micah", "old"),
    ("NAM", "Nahum", "Nahum", "old"),
    ("HAB", "Habacuc", "Habakkuk", "old"),
    ("ZEP", "Sophonias", "Zephaniah", "old"),
    ("HAG", "Aggeus", "Haggai", "old"),
    ("ZEC", "Zacharias", "Zechariah", "old"),
    ("MAL", "Malachias", "Malachi", "old"),
    ("1MA", "1 Machabees", "1 Maccabees", "old"),
    ("2MA", "2 Machabees", "2 Maccabees", "old"),
    ("MAT", "Matthew", "Matthew", "new"),
    ("MRK", "Mark", "Mark", "new"),
    ("LUK", "Luke", "Luke", "new"),
    ("JHN", "John", "John", "new"),
    ("ACT", "Acts", "Acts", "new"),
    ("ROM", "Romans", "Romans", "new"),
    ("1CO", "1 Corinthians", "1 Corinthians", "new"),
    ("2CO", "2 Corinthians", "2 Corinthians", "new"),
    ("GAL", "Galatians", "Galatians", "new"),
    ("EPH", "Ephesians", "Ephesians", "new"),
    ("PHP", "Philippians", "Philippians", "new"),
    ("COL", "Colossians", "Colossians", "new"),
    ("1TH", "1 Thessalonians", "1 Thessalonians", "new"),
    ("2TH", "2 Thessalonians", "2 Thessalonians", "new"),
    ("1TI", "1 Timothy", "1 Timothy", "new"),
    ("2TI", "2 Timothy", "2 Timothy", "new"),
    ("TIT", "Titus", "Titus", "new"),
    ("PHM", "Philemon", "Philemon", "new"),
    ("HEB", "Hebrews", "Hebrews", "new"),
    ("JAS", "James", "James", "new"),
    ("1PE", "1 Peter", "1 Peter", "new"),
    ("2PE", "2 Peter", "2 Peter", "new"),
    ("1JN", "1 John", "1 John", "new"),
    ("2JN", "2 John", "2 John", "new"),
    ("3JN", "3 John", "3 John", "new"),
    ("JUD", "Jude", "Jude", "new"),
    ("REV", "Apocalypse", "Revelation", "new"),
]

# A sitting is at most this many chapters, and never crosses a book.
MAX_CHAPTERS = 4
# Stop before adding a chapter that would push the sitting past this many
# verses, so a run of long chapters is not four full chapters of dense prose.
VERSE_CAP = 160
# A single chapter this long is its own sitting. In engDRA that is Psalm 118
# (Vulgate; Hebrew 119), 176 verses. The next longest chapter is Psalm 77
# at 72, which still shares a sitting.
SOLO_VERSES = 150

# 1899 readings used to refuse a bad parse. The verse text is the whole verse
# as printed, including a Latin superscription when Challoner numbered it.
SPOT_VERSES: dict[tuple[str, int, int], str] = {
    ("JHN", 1, 1): "In the beginning was the Word, and the Word was with God, and the Word was God.",
    ("GEN", 1, 1): "In the beginning God created heaven, and earth.",
    ("PSA", 22, 1): "A psalm for David. The Lord ruleth me: and I shall want nothing.",
    ("MAT", 6, 9): "Thus therefore shall you pray: Our Father who art in heaven, hallowed be thy name.",
    ("LUK", 1, 28): "And the angel being come in, said unto her: Hail, full of grace, the Lord is with thee: blessed art thou among women.",
    ("TOB", 12, 12): "When thou didst pray with tears, and didst bury the dead, and didst leave thy dinner, and hide the dead by day in thy house, and bury them by night, I offered thy prayer to the Lord.",
    ("WIS", 3, 1): "But the souls of the just are in the hand of God, and the torment of death shall not touch them.",
    ("2MA", 12, 46): "It is therefore a holy and wholesome thought to pray for the dead, that they may be loosed from sins.",
    ("SIR", 1, 1): "All wisdom is from the Lord God, and hath been always with him, and is before all time.",
    ("DAN", 13, 1): "Now there was a man that dwelt in Babylon, and his name was Joakim:",
    ("ROM", 8, 28): "And we know that to them that love God, all things work together unto good, to such as, according to his purpose, are called to be saints.",
    ("REV", 22, 21): "The grace of our Lord Jesus Christ be with you all. Amen.",
}

_WORD = re.compile(r"\\w\s*(.*?)\|[^\\]*?\\w\*", re.DOTALL)
_MARKER = re.compile(r"\\[A-Za-z0-9+]+\*?")
_SPACE = re.compile(r"\s+")
EXPECTED_CHAPTERS = {
    "GEN": 50,
    "EST": 16,
    "PSA": 150,
    "BAR": 6,
    "DAN": 14,
    "MAL": 4,
    "MAT": 28,
    "REV": 22,
    "SIR": 51,
    "TOB": 14,
}
EXPECTED_VERSES = {
    "EST": 275,
    "DAN": 531,
    "PSA": 2530,
}
CHUNKING_RULE = (
    "Walk the 73 books of the 1899 Douay-Rheims in Catholic canonical order. "
    "Each sitting stays inside one book and takes up to 4 chapters. "
    "Adding a chapter that would push the sitting past 160 verses closes it early, "
    "and a chapter of 150 or more verses stands alone (Psalm 118, the 176-verse acrostic). "
    "A one-chapter tail is rebalanced with the previous sitting when both results stay "
    "within 4 chapters and 160 verses. Every chapter appears in exactly one sitting. "
    "Psalms keep Vulgate chapter numbers. In each day, from and to are chapter numbers, "
    "page is the USFM book id, part is the Douay-Rheims book name, and paragraphCount "
    "is the number of chapters in the sitting."
)


def fail(message: str) -> None:
    print(f"error: {message}", file=sys.stderr)
    raise SystemExit(1)


def download(url: str, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    print(f"Downloading {url}")
    urllib.request.urlretrieve(url, destination)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def clean_verse(raw: str) -> str:
    """Drop Strong's words and any leftover USFM markers. Keep the words."""
    text = _WORD.sub(lambda match: match.group(1), raw)
    text = text.replace("\\w*", "")
    text = _MARKER.sub("", text)
    text = text.replace("\u00a0", " ")
    text = _SPACE.sub(" ", text).strip()
    return text


def parse_usfm(text: str) -> tuple[str, list[dict]]:
    book_id = None
    chapters: list[dict] = []
    current: dict | None = None
    verse_num: int | None = None
    verse_parts: list[str] = []

    def flush_verse() -> None:
        nonlocal verse_num, verse_parts
        if current is None or verse_num is None:
            verse_parts = []
            verse_num = None
            return
        cleaned = clean_verse(" ".join(verse_parts))
        if not cleaned:
            fail(f"empty verse {book_id} {current['chapter']}:{verse_num}")
        current["verses"].append({"verse": verse_num, "text": cleaned})
        verse_num = None
        verse_parts = []

    for line in text.splitlines():
        stripped = line.strip()
        if not stripped:
            continue
        if stripped.startswith("\\id "):
            book_id = stripped.split()[1]
            continue
        chapter_match = re.match(r"\\c\s+(\d+)\s*$", stripped)
        if chapter_match:
            flush_verse()
            current = {"chapter": int(chapter_match.group(1)), "verses": []}
            chapters.append(current)
            continue
        verse_match = re.match(r"\\v\s+(\d+)\s*(.*)$", stripped)
        if verse_match:
            flush_verse()
            if current is None:
                fail(f"verse before a chapter in {book_id}")
            verse_num = int(verse_match.group(1))
            remainder = verse_match.group(2)
            verse_parts = [remainder] if remainder else []
            continue
        if verse_num is not None:
            verse_parts.append(stripped)
    flush_verse()
    if not book_id:
        fail("USFM file has no \\id")
    return book_id, chapters


def psalm_hebrew(chapter: int, verse_count: int) -> tuple[int, str, list[dict] | None]:
    """Vulgate psalm number → Hebrew number, plus verse ranges for the splits.

    Psalms 1–8 and 148–150 match. Psalms 10–112 and 116–145 are one ahead of
    the Hebrew number. The splits Challoner inherited from the Vulgate are
    9/10, 113/114–115, 114–115/116, and 146–147/147.
    """
    if chapter == 9:
        if verse_count != 39:
            fail(f"Psalm 9 has {verse_count} verses; the 9/10 split expects 39")
        return 9, "9–10", [
            {"fromVerse": 1, "toVerse": 1, "hebrewPsalm": 9},
            {
                "fromVerse": 2,
                "toVerse": 21,
                "hebrewPsalm": 9,
                "hebrewFrom": 1,
                "hebrewTo": 20,
            },
            {
                "fromVerse": 22,
                "toVerse": 39,
                "hebrewPsalm": 10,
                "hebrewFrom": 1,
                "hebrewTo": 18,
            },
        ]
    if chapter == 113:
        if verse_count != 26:
            fail(f"Psalm 113 has {verse_count} verses; the 114/115 split expects 26")
        return 114, "114–115", [
            {
                "fromVerse": 1,
                "toVerse": 8,
                "hebrewPsalm": 114,
                "hebrewFrom": 1,
                "hebrewTo": 8,
            },
            {
                "fromVerse": 9,
                "toVerse": 26,
                "hebrewPsalm": 115,
                "hebrewFrom": 1,
                "hebrewTo": 18,
            },
        ]
    if chapter == 114:
        if verse_count != 9:
            fail(f"Psalm 114 has {verse_count} verses; Hebrew 116:1–9 expects 9")
        return 116, "116:1–9", [
            {
                "fromVerse": 1,
                "toVerse": 9,
                "hebrewPsalm": 116,
                "hebrewFrom": 1,
                "hebrewTo": 9,
            }
        ]
    if chapter == 115:
        if verse_count != 10:
            fail(f"Psalm 115 has {verse_count} verses; Hebrew 116:10–19 expects 10")
        return 116, "116:10–19", [
            {
                "fromVerse": 1,
                "toVerse": 10,
                "hebrewPsalm": 116,
                "hebrewFrom": 10,
                "hebrewTo": 19,
            }
        ]
    if chapter == 146:
        if verse_count != 11:
            fail(f"Psalm 146 has {verse_count} verses; Hebrew 147:1–11 expects 11")
        return 147, "147:1–11", [
            {
                "fromVerse": 1,
                "toVerse": 11,
                "hebrewPsalm": 147,
                "hebrewFrom": 1,
                "hebrewTo": 11,
            }
        ]
    if chapter == 147:
        if verse_count != 9:
            fail(f"Psalm 147 has {verse_count} verses; Hebrew 147:12–20 expects 9")
        return 147, "147:12–20", [
            {
                "fromVerse": 1,
                "toVerse": 9,
                "hebrewPsalm": 147,
                "hebrewFrom": 12,
                "hebrewTo": 20,
            }
        ]
    if chapter <= 8 or chapter >= 148:
        hebrew = chapter
    elif chapter <= 112:
        hebrew = chapter + 1
    elif chapter <= 145:
        hebrew = chapter + 1
    else:
        fail(f"unhandled psalm {chapter}")
    return hebrew, str(hebrew), None


def load_books(zf: zipfile.ZipFile) -> dict[str, list[dict]]:
    found: dict[str, list[dict]] = {}
    for info in zf.infolist():
        if not info.filename.endswith(".usfm"):
            continue
        text = zf.read(info).decode("utf-8")
        book_id, chapters = parse_usfm(text)
        if book_id in found:
            fail(f"duplicate book {book_id}")
        found[book_id] = chapters
    return found


def assemble(raw_books: dict[str, list[dict]], source_hash: str) -> dict:
    books = []
    for order, (book_id, dr_name, common_name, testament) in enumerate(BOOKS, start=1):
        if book_id not in raw_books:
            fail(f"engDRA zip has no {book_id}")
        chapters_in = raw_books[book_id]
        numbers = [chapter["chapter"] for chapter in chapters_in]
        if numbers != list(range(1, len(numbers) + 1)):
            fail(f"{book_id} chapters are not 1…{len(numbers)}: {numbers[:8]}…")
        chapters = []
        verse_total = 0
        for chapter in chapters_in:
            verses = chapter["verses"]
            verse_numbers = [verse["verse"] for verse in verses]
            if verse_numbers != list(range(1, len(verse_numbers) + 1)):
                fail(f"{book_id} {chapter['chapter']} verses are not contiguous: {verse_numbers[:12]}")
            for verse in verses:
                if "\\" in verse["text"] or "|" in verse["text"] or "strong=" in verse["text"]:
                    fail(f"markup left in {book_id} {chapter['chapter']}:{verse['verse']}: {verse['text'][:80]}")
            entry = {
                "chapter": chapter["chapter"],
                "verseCount": len(verses),
                "verses": verses,
            }
            if book_id == "PSA":
                hebrew, label, ranges = psalm_hebrew(chapter["chapter"], len(verses))
                entry["hebrewPsalm"] = hebrew
                entry["hebrewLabel"] = label
                if ranges:
                    entry["hebrewRanges"] = ranges
            chapters.append(entry)
            verse_total += len(verses)
        books.append(
            {
                "id": book_id,
                "order": order,
                "testament": testament,
                "drName": dr_name,
                "commonName": common_name,
                "chapterCount": len(chapters),
                "verseCount": verse_total,
                "chapters": chapters,
            }
        )
    extra = sorted(set(raw_books) - {book[0] for book in BOOKS})
    if extra:
        fail(f"unexpected books in the zip: {extra}")
    verse_count = sum(book["verseCount"] for book in books)
    return {
        "edition": "Douay-Rheims American Edition of 1899 (Challoner revision)",
        "source": "eBible.org engDRA USFM",
        "sourceURL": SOURCE_URL,
        "sourceSHA256": source_hash,
        "license": "Public Domain",
        "rightsNote": (
            "The 1899 American edition of the Challoner Douay-Rheims is public domain. "
            "This file is a mechanical conversion of the eBible.org engDRA USFM. "
            "It is not the Original 1582/1609 Douay-Rheims, and it is not a modern "
            "typeset edition (Baronius, TAN, or von Peters)."
        ),
        "psalmNumbering": "vulgate",
        "bookCount": len(books),
        "chapterCount": sum(book["chapterCount"] for book in books),
        "verseCount": verse_count,
        "books": books,
    }


def verse_sum(counts: list[int], start: int, end: int) -> int:
    return sum(counts[start : end + 1])


def pack_book(counts: list[int]) -> list[tuple[int, int]]:
    """Return inclusive 0-based chapter index ranges."""
    groups: list[tuple[int, int]] = []
    index = 0
    total = len(counts)
    while index < total:
        if counts[index] >= SOLO_VERSES:
            groups.append((index, index))
            index += 1
            continue
        start = index
        verses = counts[index]
        index += 1
        while index < total and (index - start) < MAX_CHAPTERS:
            if counts[index] >= SOLO_VERSES:
                break
            if verses + counts[index] > VERSE_CAP:
                break
            verses += counts[index]
            index += 1
        groups.append((start, index - 1))

    if len(groups) >= 2:
        previous, tail = groups[-2], groups[-1]
        previous_len = previous[1] - previous[0] + 1
        tail_len = tail[1] - tail[0] + 1
        if tail_len == 1 and counts[tail[0]] < SOLO_VERSES and previous_len == MAX_CHAPTERS:
            moved = previous[1]
            new_previous = (previous[0], moved - 1)
            new_tail = (moved, tail[1])
            if (
                verse_sum(counts, new_previous[0], new_previous[1]) <= VERSE_CAP
                and verse_sum(counts, new_tail[0], new_tail[1]) <= VERSE_CAP
            ):
                groups[-2] = new_previous
                groups[-1] = new_tail
        elif tail_len == 1 and counts[tail[0]] < SOLO_VERSES and previous_len < MAX_CHAPTERS:
            merged = (previous[0], tail[1])
            merged_len = merged[1] - merged[0] + 1
            if merged_len <= MAX_CHAPTERS and verse_sum(counts, merged[0], merged[1]) <= VERSE_CAP:
                groups[-2] = merged
                groups.pop()
    return groups


def chapter_span(start: int, end: int) -> str:
    if start == end:
        return str(start)
    return f"{start}\u2013{end}"


def psalm_title(chapters: list[dict], start: int, end: int) -> str:
    selected = [chapter for chapter in chapters if start <= chapter["chapter"] <= end]
    labels = [chapter["hebrewLabel"] for chapter in selected]
    if start == end:
        label = labels[0]
        if label == str(start):
            return f"Psalm {start}"
        return f"Psalm {start} ({label})"
    if all(label.isdigit() for label in labels):
        numbers = [int(label) for label in labels]
        if numbers == list(range(numbers[0], numbers[0] + len(numbers))):
            # Psalms 1–8 and 148–150 use the same number in both systems.
            if numbers[0] == start and numbers[-1] == end:
                return f"Psalms {chapter_span(start, end)}"
            hebrew = str(numbers[0]) if numbers[0] == numbers[-1] else f"{numbers[0]}\u2013{numbers[-1]}"
            return f"Psalms {chapter_span(start, end)} ({hebrew})"
    return f"Psalms {chapter_span(start, end)}"


def sitting_title(book: dict, start: int, end: int) -> str:
    if book["id"] == "PSA":
        return psalm_title(book["chapters"], start, end)
    span = chapter_span(start, end)
    if book["drName"] != book["commonName"]:
        return f"{book['drName']} ({book['commonName']}) {span}"
    return f"{book['drName']} {span}"


def build_plan(bible: dict) -> dict:
    days = []
    day_number = 1
    for book in bible["books"]:
        counts = [chapter["verseCount"] for chapter in book["chapters"]]
        for start_index, end_index in pack_book(counts):
            start = start_index + 1
            end = end_index + 1
            days.append(
                {
                    "day": day_number,
                    "from": start,
                    "to": end,
                    "page": book["id"],
                    "title": sitting_title(book, start, end),
                    "part": book["drName"],
                    "paragraphCount": end - start + 1,
                }
            )
            day_number += 1
    return {"chunkingRule": CHUNKING_RULE, "days": days}


def lookup(bible: dict, book_id: str, chapter: int, verse: int) -> str:
    book = next(item for item in bible["books"] if item["id"] == book_id)
    chapter_entry = book["chapters"][chapter - 1]
    return chapter_entry["verses"][verse - 1]["text"]


def validate(bible: dict, plan: dict) -> None:
    books = bible["books"]
    if [book["id"] for book in books] != [item[0] for item in BOOKS]:
        fail("book order does not match the Catholic canon")
    if len(books) != 73:
        fail(f"expected 73 books, found {len(books)}")
    if bible["chapterCount"] != 1334 or bible["verseCount"] != 35811:
        fail(f"unexpected size {bible['chapterCount']} chapters, {bible['verseCount']} verses")
    for book in books:
        if book["chapterCount"] != len(book["chapters"]):
            fail(f"{book['id']} chapterCount mismatch")
        if book["verseCount"] != sum(chapter["verseCount"] for chapter in book["chapters"]):
            fail(f"{book['id']} verseCount mismatch")
        expected = EXPECTED_CHAPTERS.get(book["id"])
        if expected is not None and book["chapterCount"] != expected:
            fail(f"{book['id']} has {book['chapterCount']} chapters, expected {expected}")
        expected_verses = EXPECTED_VERSES.get(book["id"])
        if expected_verses is not None and book["verseCount"] != expected_verses:
            fail(f"{book['id']} has {book['verseCount']} verses, expected {expected_verses}")
        for chapter in book["chapters"]:
            for verse in chapter["verses"]:
                if "\\" in verse["text"] or "|" in verse["text"]:
                    fail(f"marker in {book['id']} {chapter['chapter']}:{verse['verse']}")
    for (book_id, chapter, verse), expected in SPOT_VERSES.items():
        actual = lookup(bible, book_id, chapter, verse)
        if actual != expected:
            fail(f"{book_id} {chapter}:{verse}\n  expected: {expected}\n  actual:   {actual}")
    psalms = next(book for book in books if book["id"] == "PSA")
    psalm_22 = psalms["chapters"][21]
    if psalm_22["hebrewPsalm"] != 23 or psalm_22["hebrewLabel"] != "23":
        fail("Psalm 22 should carry Hebrew 23")
    if "The Lord ruleth me" not in psalm_22["verses"][0]["text"]:
        fail("Psalm 22:1 lost the shepherd line")

    seen: set[tuple[str, int]] = set()
    previous_order = 0
    for index, day in enumerate(plan["days"], start=1):
        if day["day"] != index:
            fail(f"day number {day['day']} is not sequential at {index}")
        keys = set(day)
        if keys != {"day", "from", "to", "page", "title", "part", "paragraphCount"}:
            fail(f"day {index} keys {sorted(keys)}")
        if day["to"] < day["from"] or day["paragraphCount"] != day["to"] - day["from"] + 1:
            fail(f"day {index} chapter span does not match paragraphCount")
        if day["paragraphCount"] > MAX_CHAPTERS:
            fail(f"day {index} has {day['paragraphCount']} chapters")
        book = next(item for item in books if item["id"] == day["page"])
        if book["order"] < previous_order:
            fail(f"day {index} goes backwards through the canon")
        previous_order = book["order"]
        if day["part"] != book["drName"]:
            fail(f"day {index} part {day['part']} is not {book['drName']}")
        for chapter in range(day["from"], day["to"] + 1):
            key = (book["id"], chapter)
            if key in seen:
                fail(f"{book['id']} {chapter} is in more than one sitting")
            seen.add(key)
            if not 1 <= chapter <= book["chapterCount"]:
                fail(f"day {index} points at missing {book['id']} {chapter}")
    expected_pairs = {
        (book["id"], chapter["chapter"]) for book in books for chapter in book["chapters"]
    }
    if seen != expected_pairs:
        missing = sorted(expected_pairs - seen)[:8]
        fail(f"plan does not cover every chapter, for example {missing}")

    lengths = [day["paragraphCount"] for day in plan["days"]]
    print(
        f"Plan: {len(plan['days'])} sittings, "
        f"chapters/sitting min {min(lengths)} max {max(lengths)} "
        f"avg {sum(lengths) / len(lengths):.2f}"
    )
    print(f"Books {len(books)}, chapters {bible['chapterCount']}, verses {bible['verseCount']}")


def write_json(path: Path, payload: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        json.dump(payload, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def build_from_zip(zip_path: Path) -> None:
    source_hash = sha256(zip_path)
    with zipfile.ZipFile(zip_path) as archive:
        bible = assemble(load_books(archive), source_hash)
    plan = build_plan(bible)
    validate(bible, plan)
    write_json(TEXT_PATH, bible)
    write_json(PLAN_PATH, plan)
    print(f"Wrote {TEXT_PATH.relative_to(ROOT)}")
    print(f"Wrote {PLAN_PATH.relative_to(ROOT)}")
    print(f"Source SHA-256 {source_hash}")


def check_only() -> None:
    bible = json.loads(TEXT_PATH.read_text(encoding="utf-8"))
    plan = json.loads(PLAN_PATH.read_text(encoding="utf-8"))
    validate(bible, plan)
    print("Checked bundled JSON.")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zip", type=Path, help="engDRA USFM zip to read instead of downloading")
    parser.add_argument("--check-only", action="store_true", help="validate the JSON already in the tree")
    args = parser.parse_args()
    if args.check_only:
        check_only()
        return
    zip_path = args.zip
    if zip_path is None:
        if not DEFAULT_ZIP.exists():
            download(SOURCE_URL, DEFAULT_ZIP)
        zip_path = DEFAULT_ZIP
    if not zip_path.exists():
        fail(f"zip not found: {zip_path}")
    build_from_zip(zip_path)


if __name__ == "__main__":
    main()
