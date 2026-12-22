# Phase 02 test report

## Executed offline checks

| Suite | Result |
|---|---|
| `python tools/check_baseline.py` | 10/10 passed |
| `python tools/check_phase01a.py` | 11/11 passed |
| `python tools/check_phase01b.py` | 10/10 passed |
| `python tools/check_phase01c.py` | 10/10 passed |
| `python tools/check_phase02.py` | 10/10 passed |
| **Total** | **51/51 passed** |

Original Phase 01C archive was checked before edits (41/41 passed); the same four inherited test scripts were rerun unchanged. These are Python configuration and source-contract checks, including seed dry run, original identity, file imports, checkout transaction structure, navigation composition, controller lifecycle, tab retention structure and confirmed-order return-to-Home hook. They do not compile or execute Dart. All 82 Phase 01C files remain present: 78 byte-identical, four intentionally changed (README, current report, landing screen and cart screen). Previous report copied to `PHASE_01C_TEST_REPORT.md`.

## Prepared Flutter tests — not executed

49 test cases total: 43 inherited plus six navigation widget tests. The new tests cover initial Home and shared toolbar, repeated switching without re-fetch, rotation-sized viewport changes, simulated cart route Back preserving Profile, asynchronous catalogue completion on another tab, and external selection/disabled navigation. The tests use fake repositories and a simulated cart route; actual Firebase auth, device rotation and the real checkout-to-Home hook are not exercised by these widget tests. Existing cart/checkout tests remain unchanged. No new dependencies.

## Runtime blockers

Flutter, Dart, Gradle, Android SDK/adb and Firebase CLI/emulator tooling are unavailable. Java alone is insufficient. No `flutter pub get`, `dart format`, `flutter analyze`, `flutter test`, APK build or device/Firebase runtime tests were run. The original Gradle wrapper recovery instructions remain in README. Reference rules unchanged and not deployed. No GitHub or live Firebase actions.

## Pending device acceptance

1. Run `flutter doctor -v`, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter run` with the project SDK requirements. Test login/signup/password reset/session routing. Verify Home initially shows greeting and real products, and only two navigation destinations exist.
2. Switch Home/Profile repeatedly; verify the toolbar remains visible, selected icon and indicator update, no duplicate catalogue grid, scroll position retained, and no crashes. Rotate portrait/landscape on both tabs; confirm selected tab and no layout overflow. Try small screen and large font. Test switching to Profile while catalogue loading/failing, then returning and retrying.
3. Open product details from Home, add items, Back, and use the shared cart action from both tabs. Confirm quantity editing, removal, totals and cart persistence. Return without placing order: originating tab remains. Submit valid checkout from each tab: confirmation includes order ID, purchased cart entries are deleted, and Home is selected. Repeat error, stale quote and retry scenarios in the Phase 01C test report.
4. Use the toolbar logout action from both tabs. Confirm Login is shown and Back cannot reopen authenticated screens. Sign in again; Home is the default. Verify cross-user cart/order permissions with reviewed live rules or an isolated test project. Profile remains a placeholder until Phase 04.
5. Build APK only after Flutter checks and device acceptance pass. GitHub and report submission remain deferred.
