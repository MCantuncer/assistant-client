# Day (iOS client)

Phase 1 of the day-tracker app: an on-device MVP for iPhone. SwiftUI, SwiftData, HealthKit (read only) and EventKit. No server is needed in Phase 1.

## Run it on your Mac

1. Install Xcode 26 or later and XcodeGen: `brew install xcodegen`
2. In this folder run `xcodegen generate`, then open `DayTracker.xcodeproj`
3. Pick your team under Signing & Capabilities for the DayTracker target, plug in the iPhone, and press Run

With a free Apple ID the app works but expires after 7 days. TestFlight and iCloud sync need the paid Apple Developer account.

## What's in Phase 1

- **Onboarding**: eight questions, then a plan written on the device from templates (training split, meal and protein targets, focus allocations, three 12-week goals). `Logic/PlanBuilder.swift`
- **Today**: streak first, Train/Eat/Work rings, a live day ribbon with open time, Up First card, the rest collapsed, and the evening close that keeps the streak.
- **Train**: week strip, routines, exercise detail with working weight, weight history chart, cues, steps, past sessions added by hand; the set logger with rest timer, records and double progression.
- **Eat**: protein and water meters, one-tap "Ate", "Something Else" without typing.
- **Work**: time, not tasks. Meetings from every calendar on the phone, focus allocations per week, focus timer.
- **Postpone**: once per area per day, 10/20/30 min offered, stepper in 5 min steps up to a hidden 2 h limit. `Logic/PostponePolicy.swift`

## Design tokens

All colors live in `Design/Tokens.swift`. The signature family (Volt, lime to aqua) is one `ColorFamily` value; change `ColorFamily.current` to try another without touching screens.

## Tests

`xcodebuild test -scheme DayTracker -destination 'platform=iOS Simulator,name=iPhone 17'` after generating the project. CI runs the same on every push (`.github/workflows/ios.yml`).
