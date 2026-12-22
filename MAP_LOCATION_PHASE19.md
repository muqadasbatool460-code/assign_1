# ShopEase 3.1.0 — Phase 19 source release candidate

**Student:** Rao Muhammad Faisal (23-CS-21)  
**Date:** 22 December 2026  
**Application version:** 3.1.0+4 (Android version name 3.1.0, version code 4)  
**Baseline:** complete Phase 18 ZIP, 264 files  
**Baseline SHA-256:** b593c25c7410af17881c41a204bf33ea775d338d312246deca68b3eaa419c362

The final map/location extension source candidate is built directly from the
Phase 18 source. Proceeding to the planned final release phase is interpreted
as approval of the proposed 3.1.0+4 version. Phase 19 changes the manifest
version, documentation and offline release checks; the application Dart
sources, Flutter test sources, dependency constraints, assets, Android project
and reference Firebase rules are byte-identical to Phase 18.

## What's included

- Original Assignment 3: account creation/login, Home catalogue/details, cart,
  atomic checkout, saved profile autofill, persistent light/dark theme,
  native sharing/email, logout, local order notifications and Orders history.
- Interactive reusable raster map, pan/zoom, deliberate pin selection, map
  loading/retry and optional foreground GPS with permission, service,
  approximate/precise accuracy, timeout and manual fallback handling.
- Optional reviewed address suggestions from approved native geocoder;
  profile pin save/edit/remove with binding to reviewed address; one-order
  pin overrides, text-only checkout, immutable order destination and historical
  map/external Maps confirmation. No tracking, route or payment service.
- Phase 18 privacy/cancellation hardening and local-only Firestore rules tests.

## Read first

1. [Windows Android Studio build / installation](docs/map_location/PHASE19_WINDOWS_BUILD.md)
2. [User and provider configuration guide](docs/map_location/PHASE19_USER_GUIDE.md)
3. [Firebase migration and rollback](docs/map_location/PHASE19_FIREBASE_HANDOVER.md)
4. [Release audit and local acceptance checklist](docs/map_location/PHASE19_RELEASE_AUDIT.md)
5. [Original master plan](docs/map_location/MASTER_PLAN_v1.0.md)

The default build is **disabled** for maps; an explicit public landmark demo
mode is available. A real private delivery map needs a separately approved
HTTPS raster tile provider (no provider endpoint or credentials are supplied).
Native geocoding is separately opt-in. Text-only checkout does not need map or
GPS permission. Creating an order still requires Firebase connectivity.

## Release status

This is a complete **source release candidate**, not an APK or a certified
production build. The authoring environment cannot resolve Dart packages,
perform Flutter analysis/tests or Android builds, run the Firebase Rules
emulator, or verify live providers/device workflows. The inherited
pubspec.lock is not regenerated; run flutter pub get before compiling. The
inherited Android release build uses debug signing for student testing only.
No live Firebase changes, provider provisioning or GitHub push. Do not
interpret the historical report's 122 Windows Flutter tests as tests of 3.1.0.
See the Phase 19 release audit for actual executed versus outstanding checks.
