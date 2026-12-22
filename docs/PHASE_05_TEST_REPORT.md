# Phase 05 test report

Phase 04: 71 inherited offline source/configuration checks passed before modifications. Phase 05 adds ten offline checks. Offline checks include source contracts and file integrity, not Dart compilation or Flutter execution. The baseline check now recognizes the three new declared dependencies as pending lockfile resolution, while checking all existing direct locked dependencies and theme/navigation source locations. Historical manifests remain intact, chained to the recorded intentional Phase 05 changes. Archive checks should be run before local dependency resolution.

Prepared Flutter tests (not executed): 73 inherited + seven settings service/URI unit tests + seven settings widget tests = 87. New tests use injected in-memory preferences/platform actions: default and restored mode, successful/failed writes, overlapping writes, disposal, support URI, global theme switching, native action delegation, error handling, logout delegation, preservation of Profile draft and selected tab. They are not native plugin or live Firebase integration tests.

Blockers: Flutter, Dart, Gradle, Android SDK and Firebase emulator tools absent; pub.dev package downloads fail DNS in the build container. Dependency resolution, updated lock generation, analyzer, formatter, Flutter tests, Android build and device verification not executed. The inherited lock is retained; run flutter pub get first. No GitHub or live Firebase operations.

## Device acceptance checklist

1. Resolve packages, run flutter analyze and flutter test, then run Android debug build. Check existing Gradle wrapper setup in README. Use authorized test Firebase data.
2. Open Profile and scroll to Settings. Switch dark mode on and off; check readable text, buttons, validation, loading states and icons on Home, details, cart, checkout, Profile, login and sign-up. Splash remains branded navy. Rotate, switch tabs and reopen app; verify preference persists and no duplicate route or lost draft.
3. Share opens the OS chooser with exact assignment text; cancel and verify normal navigation. Test sharing with a real installed app.
4. Contact support opens an email composer with configured address and subject. Test an emulator without an email client and verify the fallback. No email is sent automatically.
5. Logout via both controls, confirm Firebase session ends, Back does not reopen protected screens, and sign in with a different account; check dark-mode choice is device-wide and private data is scoped to the account.
6. Test Settings while the profile load fails, and repeat prior authentication, profile, catalogue, cart and checkout acceptance checks. Notifications are Phase 06.

## Executed results

`python -m unittest discover -s tools -p 'check*.py' -q`: 81 checks, all passed (71 inherited + 10 Phase 05). Phase 04 archive CRC passed. All 106 inherited files retained, 96 unchanged, 10 intentional modifications. New Phase 05 files include services, theme, settings section, tests and provenance documentation. No Flutter runtime success is claimed.
