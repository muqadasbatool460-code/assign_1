# Phase 04 test report

## Executed offline checks

The Phase 03 ZIP passed CRC verification and all 61 inherited offline checks before modification. All 71 offline checks passed after modification (10 baseline, 11 catalogue, 10 cart, 10 checkout, 10 navigation, 10 Home, 10 profile). Phase 04 adds ten source/configuration checks: archive provenance, UID binding, server load and auth guard, merge payload and metadata recovery, validation, form/email, retry and duplicate guard, lifecycle, unchanged shopping/rules, prepared tests. These checks are not Flutter execution. Earlier placeholder checks and test fixtures were updated to match the intended profile feature; earlier manifests remain intact and current hashes are verified through the recorded change chain.

## Prepared Flutter tests (not executed)

58 prior cases plus six profile model unit tests and nine profile widget tests (73 total). Fakes cover legacy and malformed docs, payload and validation, authenticated read-only email, save/reload preserving metadata, load retry, save retry, duplicate guard, tab persistence, stale responses and disposal. These do not exercise real Firestore transactions/security rules.

## Blockers

Flutter, Dart, Gradle, adb and Firebase CLI were not found in the environment. No Flutter SDK found in the checked standard locations. Dependency resolution, formatting/analyzer, Flutter unit/widget execution, Android build and device tests, live Firebase integration and emulator rules evaluation were not performed. No live Firebase data or rules changed. Existing Gradle wrapper recovery remains in README.

## Device acceptance checklist

1. Run flutter doctor, pub get, analyze and test; build/run on a device using a reviewed test Firebase project/rules.
2. Sign in and verify Profile shows authenticated email, existing signup name and any saved values. Email is not editable. Try blank name, invalid phone, valid 03001234567, and optional city/address. Save and check success. In Firestore compare before/after email, createdAt and unrelated fields; only editable fields should change. Confirm Home greeting updates.
3. Switch tabs and rotate while editing; save and switch again. Close/reopen and verify values persisted. Simulate missing signup document only in a test account and check recovery email/server timestamp. Sign out and use a different account, ensuring data isolation; evaluate actual owner-only rules in the emulator or test project.
4. Disconnect network before loading; retry after restoring connection. Disconnect before save; ensure error is shown, draft remains, and retry works. Rapidly tap Save; verify no duplicate submissions. Switch tabs during load/save or log out and ensure no crash or stale account state.
5. Re-test prior login, registration, password reset, catalogue loading/retry, details, add-to-cart, quantity, checkout, order success and logout. Settings and notifications belong to later phases.
