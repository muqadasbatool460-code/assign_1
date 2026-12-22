# Phase 06 test report

Phase 05 baseline: 81 offline source/configuration checks executed and passed before modifications. Phase 06 adds ten offline checks covering provenance, pinned package, manifest/Gradle, drawable and keep resource, notification content/channel, startup/permission, confirmed receipt integration, deduplication, tap/auth safety and prepared test coverage. These are static checks, not Android or Dart execution. The baseline dependency check was extended to allow the new declared but unresolved package. Historical checksum manifests are preserved and intentional changes recorded.

Prepared Flutter tests: 87 inherited plus 13 notification service/repository tests = 100. New tests exercise permission denial and recreation, initialization, tap event forwarding, permission already granted, disabled/unsupported platform, concurrent duplicates, different orders, storage failure, native failure, account change, confirmed receipt gating, failed order and receipt retry. None were executed due to lack of Flutter/Dart and Android SDK. Java exists but Gradle and the original wrapper scripts/JAR are unavailable. Package resolution, lock regeneration, Flutter analyzer/formatter, unit/widget execution, native build, emulator/device tests and live Firebase operations remain unverified.

## Device acceptance checklist

1. Follow README build setup, resolve dependencies and run Flutter analysis/tests and Android debug APK build. Confirm no native Gradle/plugin compatibility errors. Test on Android 13+ and an older supported Android version.
2. Fresh install on Android 13+: sign in, confirm one permission prompt; deny and reopen/sign out and back in, verify no repeated prompt. Place an order and confirm it succeeds and cart clears without a notification. Enable notifications in Android Settings and verify the next successful order posts one alert.
3. Grant permission on a fresh install. Android Settings > Apps > ShopEase > Notifications should show Orders. Verify exact title and order ID plus 3–5 day message, cart icon and readable native notification. Use two separate successful orders, confirm distinct alerts; check no alert on failed or rejected checkout.
4. Tap a notification while Profile is visible, while app is backgrounded and after process termination (not Android force-stop). Confirm app opens, tapped alert disappears and ordinary sign-in/Home routing works. An open checkout/detail/cart must not be discarded by a warm tap. Verify a signed-out tap goes to Login, not a protected screen.
5. Simulate uncertain receipt recovery with the same attempt ID using an isolated test environment, verify no repeated local alert. Confirm permission and native errors never block order placement. Test notification disabled at app/channel level and with missing/failed platform integration. Claim-before-post intentionally permits lost alerts on failure; no retry queue.
6. Repeat earlier authentication, profile, Home navigation, cart, checkout, dark mode, share, support and logout checks using authorized test data. No rules or Firebase data changed during implementation.

## Executed results

Run `python -m unittest discover -s tools -p 'check*.py' -q` against this packaged archive before `flutter pub get`. Executed: 91 offline checks, all passed (81 inherited + 10 Phase 06). The seed script dry run also passed without remote access. All 117 inherited files remain present; 109 are byte-identical and eight are intentionally updated. `pubspec.lock` is unchanged and must be resolved locally. See Phase 05 archived report for earlier results.
