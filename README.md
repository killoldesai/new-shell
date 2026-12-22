# New Shell

A clay hermit crab eats what you want to send your ex, and your no-contact days add up to better shells.

Native SwiftUI for iPhone and iPad, iOS 17 or later, in five languages. GitHub Actions builds it, runs the tests and saves screenshots of a large and a small iPhone and an iPad with each push to `main`.

On a Mac: `brew install xcodegen && xcodegen generate && open NewShell.xcodeproj`

- `Rules.swift`: day counting, with tests
- `Motion.swift`: the approved animation timings
- `SceneView.swift`: beach and crab
- `StageView.swift`: home, picker, note and Hold on
- `Shop.swift`: the one-time unlock, with tests that use Apple's test shop
- `Share.swift`: share card and the new shell moment
- `Pages.swift`: welcome, days, contact, shells, settings, colours and privacy
- `Shared.swift`, `Look.swift`: used by the app and the widgets
- `WidgetPlan.swift`, `WidgetViews.swift`: when the crab moves in a widget, and how the widgets look, with tests
- `WidgetsPage.swift`: try the widgets and switch them on or off
- `Tour.swift`: the first-visit walkthroughs
- `NewShellWidget/`: home and lock screen widgets
- `tools/translations.txt`, `tools/plurals.txt`: every text in every language. After a change, run `python tools/translate.py`

Widgets share data with the app through the App Group `group.app.newshell.crab`. It must be made once in the Apple Developer account.

What people type is never saved, logged or sent.
