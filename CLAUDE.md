# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

### Project basics
- Xcode project: `Cultivation.xcodeproj`
- iOS app scheme: `Cultivation`
- watchOS app scheme: `Cultivation Watch App`
- There are currently no test targets in the project.

### List schemes
```bash
xcodebuild -list -project "Cultivation.xcodeproj"
```

### Build iOS app
```bash
xcodebuild -project "Cultivation.xcodeproj" -scheme "Cultivation" -configuration Debug -destination 'generic/platform=iOS Simulator' build
```

### Build watchOS app
```bash
xcodebuild -project "Cultivation.xcodeproj" -scheme "Cultivation Watch App" -configuration Debug -destination 'generic/platform=watchOS Simulator' build
```

### Run all tests
There are no XCTest targets yet. If tests are added later, use:
```bash
xcodebuild test -project "Cultivation.xcodeproj" -scheme "Cultivation" -destination 'platform=iOS Simulator,name=iPhone 16'
```

### Run a single test
There are no tests yet. Once tests exist, use:
```bash
xcodebuild test -project "Cultivation.xcodeproj" -scheme "Cultivation" -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:TargetName/TestCaseName/testMethodName
```

## Architecture overview

This is a paired iPhone + Apple Watch SwiftUI game project. The Apple Watch app is the primary gameplay runtime and authoritative state machine; the iPhone app is a companion experience with its own UI/task interactions, replay/presentation flows, membership purchase UI, and sync mirror of progression.

### High-level split
- `Cultivation/`: iOS app target.
- `Cultivation Watch App/`: watchOS app target.
- `GameConfig.swift`: shared tuning constants included in both targets.
- Root markdown docs (`Overview.md`, `TECHNICAL_ARCHITECTURE.md`, `ANDROID_MIGRATION_DEV_GUIDE.md`) describe product rules and intended architecture; use them to preserve gameplay semantics.

### Core game model is duplicated across iOS and watchOS
The domain data is intentionally mirrored in both targets rather than extracted into a shared framework.
- iOS definitions live mainly in `Cultivation/HomePageView.swift` and `Cultivation/PhoneGameSystem.swift`.
- watchOS definitions live in `Cultivation Watch App/CultivationSystem.swift`.

These mirrored definitions include:
- `SpiritRoot`
- `Realm`
- `TaskType` / `CultivationTask`
- `Monster`
- `CloudItem`
- `StoryEvent`

When changing progression constants, task pools, realm thresholds, event percentages, or IDs, keep iOS and watchOS copies aligned.

### State ownership and gameplay flow
#### watchOS is the main game state machine
`Cultivation Watch App/CultivationState.swift` is the core gameplay engine. It owns:
- explicit phase routing via `CultivationState.Phase`
- gacha/start flow
- task generation and execution
- combat/story/cloud-travel resolution
- breakthrough and tribulation flow
- reincarnation/reset behavior
- persistence and recovery after process death
- push of authoritative state back to phone

The watch `ContentView.swift` is mostly a phase router over this state machine.

#### iPhone is a lighter companion state
`Cultivation/CultivationState.swift` is not a full mirrored phase enum. It stores synced progression fields plus iPhone-specific UI state such as:
- phone gacha overlays
- phone battle overlay state
- task result dialogs
- toast/alert/floating text
- tribulation replay / summary presentation

The iPhone home UI is composed around `HomePageView.swift`, `RealmHeroView.swift`, `RealmStatusCard.swift`, `StatsGridView.swift`, and `PhoneTaskOverlay.swift`.

### Sync architecture
Phone/watch sync is built directly on `WatchConnectivity`.
- iOS side: `Cultivation/PhoneSyncManager.swift`
- watchOS side: `Cultivation Watch App/WatchSyncManager.swift`
- shared wire shape is duplicated as `CultivationSyncDTO` in both targets

Two channels are used:
- `sendMessage` for immediate event-style delivery
- `updateApplicationContext` for latest-state mirroring

Important sync rules:
- Progress conflict resolution prefers higher progress, comparing `ascensionCount`, then realm, then qi.
- Phone may reject incoming watch data and push its own DTO back if local progress is higher.
- Watch only accepts phone overwrites in safe phases (`start`, `game`, `end`) to avoid corrupting tribulation or intermediate task states.
- Membership and analytics user ID also sync through `WatchConnectivity` with separate message keys.

### Persistence and recovery
#### watchOS persistence
`Cultivation Watch App/PlayerStorage.swift` stores:
- `PlayerState` for gameplay progress
- `HealthUsageState` for consumed HealthKit-derived resources

The watch app persists enough state to recover important interrupted flows, especially tribulation outcome recovery after app termination.

#### iOS persistence
`Cultivation/Cultivation/PhoneSyncManager.swift` contains `CultivationStorage`, which stores the latest synced DTO and some companion-side metadata such as avatar/name. The iPhone acts more like a mirrored cache plus local companion UI state than a full authoritative save system.

### Health integration
Health data feeds extra task opportunities / stamina systems on both sides.
- iOS: `Cultivation/HealthDataManager.swift`
- watchOS: `Cultivation Watch App/HealthKitManager.swift`

Tracked metrics include:
- steps
- mindful minutes
- active calories
- sleep

The watch side additionally tracks consumed portions of those metrics so only deltas become extra refreshes over time. Sleep uses a custom query window from yesterday 20:00 to today 20:00 rather than simple calendar-day boundaries.

### Membership / IAP
- iOS: `Cultivation/MembershipManager.swift`
- watchOS: `Cultivation Watch App/WatchMembershipManager.swift`

This is a one-time premium unlock using StoreKit, cached locally and synchronized cross-device. Avoid adding sync loops: remote-applied membership updates intentionally do not echo back.

### Analytics / networking
- iOS analytics/networking: `Cultivation/AnalyticsTracker.swift`
- watch analytics/networking: `Cultivation Watch App/AnalyticsTracker.swift`

Both apps report launch/payment analytics through the tracker files and collect local device/network metadata for the payload.

### Localization and assets
Both targets have their own `Localization.swift` and localized resource folders (`en.lproj`, `zh-Hans.lproj`). Text is frequently resolved through the `L.text(...)` / `L.choose(...)` helpers rather than hardcoded strings. Keep new user-facing copy localized in both targets.

### Practical guidance for edits
- Treat the watch app as the source of truth for core gameplay semantics.
- When changing gameplay rules, inspect both `Cultivation Watch App/CultivationState.swift` and `Cultivation/CultivationState.swift` plus both game-system/domain files.
- When changing sync behavior, update both DTO definitions and both sync managers together.
- When changing shared tuning values, check whether they belong in `GameConfig.swift` versus duplicated per-target model data.
- If adding tests in the future, the cleanest seams are gameplay rule calculations, sync conflict resolution, and health-to-refresh conversion logic.
