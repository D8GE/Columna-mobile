# Columna

The Catechism every day. Columna is an iPhone app that walks you through the Catechism of the Catholic Church a little at a time, and it also includes a year-long plan through the Douay-Rheims Bible.

[Download on the App Store](https://apps.apple.com/us/app/columna-mobile/id6816471336)

## What it does

- A daily Journey through the Catechism. Each sitting is a short range of official paragraphs, about five minutes of reading.
- The Catechism text itself is not in the app. Tapping a day opens the matching English page on vatican.va.
- Pillars lets you browse by the four parts of the Catechism: the Creed, the sacraments, the moral life, and prayer.
- A bundled 1899 Challoner Douay-Rheims, with a reading plan that covers the whole Bible in about a year. (coming soon)
- Streaks, including a one-day grace if you miss a sitting, and optional daily reminders.
- Private reflections, stored on the device.
- First-launch onboarding, and a dark mode setting.

There is no account and no backend. Your place, streak, notes, and reminder time stay on the iPhone.

## How it's built

SwiftUI and SwiftData. The deployment target is iOS 17.0.

Catechism sittings and Vatican page codes live in `Columna/Catechism/journey-curriculum.json` and `vatican-page-map.json`. The official text is always loaded from [vatican.va](https://www.vatican.va/archive/ENG0015/).

The Bible text is the public-domain 1899 Challoner Douay-Rheims from [eBible.org](https://ebible.org/Scriptures/engDRA_usfm.zip). `scripts/build_douay_rheims.py` downloads that source and writes `Columna/Bible/douay-rheims.json` and `bible-curriculum.json`. See `Columna/Bible/README.md` for provenance and how to regenerate the files.

## Building the project

Open `Columna.xcodeproj` in Xcode. The app target is `Columna`; tests are in `ColumnaTests`.

Signing is automatic, but you need to set your own Development Team in the project. The checked-in team ID is for the App Store build, not for other machines.

## License

See LICENSE.
