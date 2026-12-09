# DayMark — App Store Publishing Guide

Checklist and technical reference for archiving, reviewing, and publishing **DayMark** (`com.akashnehere.daymark`) and **DayMark Widgets** (`com.akashnehere.daymark.widgets`) to TestFlight and the iOS App Store.

---

## 1. Pre-Publish Compliance Built Into the Project

| Requirement | Implementation | Location |
| --- | --- | --- |
| **Privacy Manifest (Required Reason APIs)** | Declares `NSPrivacyTracking = false`, empty collected data types, `UserDefaults` (`CA92.1`, `1C8F.1`), and `FileTimestamp` (`C617.1`) for both app and widget extension | [Daymark/PrivacyInfo.xcprivacy](../ios/Daymark/PrivacyInfo.xcprivacy), [DaymarkWidgets/PrivacyInfo.xcprivacy](../ios/DaymarkWidgets/PrivacyInfo.xcprivacy) |
| **Export Compliance** | `ITSAppUsesNonExemptEncryption = false` avoids manual encryption prompts on every TestFlight/App Store upload | [Info.plist](../ios/Daymark/Info.plist) |
| **Face ID Purpose String** | `NSFaceIDUsageDescription` (`"DayMark uses Face ID to lock your personal habit log."`) | [Info.plist](../ios/Daymark/Info.plist) |
| **App Category** | `LSApplicationCategoryType = public.app-category.productivity` | [Info.plist](../ios/Daymark/Info.plist) |
| **App Icon** | Opaque `1024×1024` RGB PNG (`hasAlpha: no`) | [AppIcon.png](../ios/Daymark/Assets.xcassets/AppIcon.appiconset/AppIcon.png) |
| **Debug-Only Test Tools** | Sample routine generator (`loadSampleRoutine` + Developer section) gated behind `#if DEBUG` | [DaymarkStore.swift](../ios/Daymark/App/DaymarkStore.swift), [SettingsView.swift](../ios/Daymark/Views/Settings/SettingsView.swift) |
| **Zero Crash-on-Missing Storage** | Non-fatal SQLite fallback without `try!` in `DaymarkStore` | [DaymarkStore.swift](../ios/Daymark/App/DaymarkStore.swift) |

---

## 2. Paid Apple Developer Account Steps (Before Archiving)

Publishing to TestFlight or the App Store requires an enrolled **Apple Developer Program** team:

1. **Bundle Identifiers & App Group (Apple Developer Portal / Xcode Signing & Capabilities):**
   - Register `com.akashnehere.daymark` (App) and `com.akashnehere.daymark.widgets` (Widget Extension).
   - Register App Group `group.com.akashnehere.daymark` and attach it to both App IDs so widgets share the SQLite store and preferences seamlessly with the main app.
2. **Optional CloudKit Sync Activation (`SyncConfiguration.swift`):**
   - Currently dark-flagged to `.local` so Personal Team development works without iCloud entitlements.
   - To enable native iCloud CloudKit sync for App Store release:
     1. In Xcode → `Daymark` target → **Signing & Capabilities** → add **iCloud**, check **CloudKit**, and select `iCloud.com.akashnehere.daymark`.
     2. In [SyncConfiguration.swift](../Packages/DaymarkCore/Sources/DaymarkCore/Storage/SyncConfiguration.swift), switch `activeMode` to `.iCloud` (or add `DAYMARK_ICLOUD_SYNC` to `SWIFT_ACTIVE_COMPILATION_CONDITIONS`).
3. **Version & Build Numbers:**
   - Bump `MARKETING_VERSION` (`1.0`) and increment `CURRENT_PROJECT_VERSION` (`1`, `2`, ...) before each App Store Connect upload.

---

## 3. App Store Connect Metadata & Privacy Labels

- **App Privacy ("App Store Connect → App Privacy"):**
  - Select **"No, we do not collect data from this app"** (`Data Not Collected`), matching both `PrivacyInfo.xcprivacy` manifests.
  - Only local SQLite persistence (`Application Support` / App Group container) and optional user-initiated JSON export/folder backup are used; zero third-party analytics or ad SDKs exist.
- **Screenshots (iPhone Portrait Only, `TARGETED_DEVICE_FAMILY = 1`):**
  - Capture `6.9"` (or `6.7"`) and `6.5"` iPhone screenshots across:
    1. **Today** (daily progress ring + mixed checkbox/numeric habits)
    2. **Insights** (completion heatmap 7D/30D/90D + completion trend chart)
    3. **History** (monthly calendar dots + past day check-in)
    4. **Repeating Reminders** (Habit editor showing 45-minute window setup)
    5. **Home Screen / Lock Screen Widgets**
- **App Review Notes:**
  - **Face ID / Biometrics:** Optional App Lock under *Settings → General → Authentication* (`LocalAuthentication`). Not required to use core habit tracking.
  - **Notifications:** Local `UNUserNotificationCenter` fixed-time and repeating interval reminders configured per habit in the Habit Editor.
  - **Widgets:** Interactive Home Screen (`ToggleHabitIntent`) and Lock Screen summary widgets share data via `group.com.akashnehere.daymark`.

---

## 4. Release Verification Commands

Run before archiving in Xcode (**Product → Archive**):

```bash
# 1. Core package unit tests
swift test --package-path Packages/DaymarkCore

# 2. Clean Release build (iOS device)
xcodebuild -project ios/Daymark.xcodeproj \
  -scheme Daymark \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/daymark-release \
  CODE_SIGNING_ALLOWED=NO build
```
