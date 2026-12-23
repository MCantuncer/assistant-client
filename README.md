# Assist (iOS client)

Phase 1 of the day-tracker app: an on-device MVP for iPhone, built with SwiftUI, SwiftData, HealthKit (read only) and EventKit. No server is needed in Phase 1. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the module layout.

## Run it on your Mac

1. Install Xcode 26 or later and XcodeGen: `brew install xcodegen`
2. Run `xcodegen generate`, then open `DayTracker.xcodeproj`
3. Optional: copy `Configs/Local.xcconfig.example` to `Configs/Local.xcconfig` and set your team, or pick it in Signing & Capabilities
4. Plug in the iPhone, choose it as the destination, and press Run

A free Apple ID works for your own phone, HealthKit included; the install expires after 7 days. TestFlight and iCloud sync need the paid Apple Developer Program.

## Tests

```sh
swift test --package-path Packages/Domain          # rules, no simulator needed
xcodebuild test -scheme DayTracker -destination 'platform=iOS Simulator,name=iPhone 17'
```

## Lint and format

`swiftlint` and `swiftformat .` use the configs in the repo root. CI runs SwiftLint on every pull request.
