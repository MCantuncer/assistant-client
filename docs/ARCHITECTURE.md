# Architecture

The app runs fully on the phone in Phase 1. Code is split into Swift packages so each layer has one job and the rules can be tested without a simulator.

```
DayTracker (app target)        entry point, signing, Info.plist, assets
└── Packages/DayKit
    ├── Features               SwiftUI screens and their view logic
    ├── Integrations           HealthKit, EventKit, notifications
    ├── Persistence            SwiftData models, schema versions, plan storage
    └── DesignSystem           tokens and reusable components
└── Packages/Domain            pure rules, Foundation only
```

Dependencies point one way: `Features` uses everything below it; `Persistence` and `Integrations` use `Domain`; `DesignSystem` knows nothing about the product; `Domain` knows nothing about UI or storage.

## Modules

| Module | Holds | Rule |
| --- | --- | --- |
| Domain | Plan builder and exercise library, streaks, postpone policy, progression, day planner | No UI, no storage, no Apple frameworks beyond Foundation. Builds and tests on Linux. |
| DesignSystem | Color, spacing, radius and type tokens; cards, buttons, rings, bars, rows | No product words. Every color comes from `Theme`; the hue family is one value in `ColorFamily.current`. |
| Persistence | `@Model` types, `SchemaV1`, `AppMigrationPlan`, `AppStore.makeContainer`, `PlanStore`, debug sample data | Any change to a stored property adds a new schema version and a migration stage. |
| Integrations | `HealthService`, `CalendarService`, `NotificationService` | Read only. Permissions are asked at the moment they are needed. |
| Features | Onboarding, Today, Train, Eat, Work, Progress, Settings | Screens read the store with `@Query` and call Domain for decisions. |

## Build configurations

`Configs/*.xcconfig` hold build settings. Debug builds use the bundle id `com.mcantuncer.dayvam.dev` and the name "Dayvam Dev", so they install beside a release build. Put your signing team in `Configs/Local.xcconfig` (git-ignored).

## Concurrency

Swift 6 language mode. UI modules default to the main actor; Domain is nonisolated and `Sendable`.

## Languages

English is the main language; Turkish is the second. People pick the app's language in iOS Settings (Settings opens it from the "Language" row), so the app follows Apple's per-app language setting.

- Screen text lives in `DayTracker/Resources/Localizable.xcstrings`, permission texts in `InfoPlist.xcstrings`. Both are in the app target, so `Text("…")` and `String(localized:)` in the packages find them in the main bundle. A `String` parameter is not localized by itself: wrap it in `String(localized:)`. Write each branch of a ternary as its own `String(localized:)`.
- The plan stores names and goals in English (exercises with cues and steps, routines, splits, meals, recipes, foods, focus kinds, goal titles). Screens show them with `Content.text(_:)`, which looks them up in `Content.xcstrings`. History never mixes languages, and switching language changes everything at once. A new exercise, recipe or food needs a Turkish line there.
- Goal titles carry numbers and lift names. Domain writes them from fixed patterns (`GoalWriter.formats`, filled with `Phrase`); `GoalText.show` reads the parts back and fills the translated pattern with numbers in the current format.
- Numbers and dates use `formatted()`, never a fixed pattern, so Turkish shows "1,5" and "2.140". Use `localizedUppercase` (Turkish "i" becomes "İ").
- Turkish uses informal "sen", Turkish title case on titles and buttons, and no plural after a number ("3 antrenman").
- CI runs `scripts/check-strings.py` after the build: it fails when a text in the code has no Turkish value. It also takes Turkish screenshots (`-AppleLanguages "(tr)" -AppleLocale tr_TR`).

## Tests and CI

- `Packages/Domain/Tests`: Swift Testing, runs on Linux in CI (`swift test --package-path Packages/Domain`).
- `Packages/DayKit/Tests/PersistenceTests`: plan storage against an in-memory store.
- CI (`.github/workflows/ios.yml`): SwiftLint, Linux domain tests, then an iOS simulator build with all tests and screenshots of each tab using `-demo` sample data.

- CI also builds the release archive for a real iPhone (`scripts/archive.sh`) and checks what App Store Connect would reject.

## TestFlight

`.github/workflows/testflight.yml` runs after each merge whose iOS checks passed: it archives, signs with the certificate Apple keeps for the team, and uploads. It needs four repository secrets, listed at the top of the file, and skips itself while they are missing. The build number is the workflow's run number; the version is `MARKETING_VERSION` in `Configs/Base.xcconfig`.

## Debug launch arguments

`-demo` seeds sample data into an empty store; `-tab today|train|eat|work` opens a tab; `-settings` opens Settings. They exist in Debug builds only.
