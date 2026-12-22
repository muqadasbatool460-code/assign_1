# ShopEase — Phase 14 GPS map integration and address assistance

Full Phase 13 source extended. Application version remains 3.0.0+3.
See [implementation](docs/map_location/PHASE14_IMPLEMENTATION.md) and
[test report](docs/map_location/PHASE14_TEST_REPORT.md).

## Build locally

Open the extracted ShopEase_Assignment3 directory with pubspec.yaml. Retain your
local SDK, Gradle local properties and signing files. Run:

    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug

No Flutter SDK is available in the authoring environment; resolve dependencies and
keep the regenerated lockfile locally rather than enforcing the inherited lock.

## Map configuration

Disabled is the safe no-flag default. The classroom map uses public landmarks
only; real GPS and address assistance are deliberately blocked in demo mode.

    flutter build apk --debug --dart-define=SHOPEASE_MAP_MODE=demo

To use real delivery maps, configure an HTTPS raster tile provider explicitly
approved by the app owner for private delivery locations. Follow the Phase 11
setup guide for provider limits, legal attribution and real use. Supply actual
values instead of these illustrative placeholders (PowerShell single-line example):

    flutter build apk --debug --dart-define=SHOPEASE_MAP_MODE=configured --dart-define=SHOPEASE_TILE_PROVIDER_APPROVED=true "--dart-define=SHOPEASE_TILE_URL_TEMPLATE=https://YOUR-APPROVED-TILE-HOST/{z}/{x}/{y}.png" "--dart-define=SHOPEASE_TILE_ATTRIBUTION=Your provider attribution" "--dart-define=SHOPEASE_TILE_ATTRIBUTION_URL=https://YOUR-APPROVED-TILE-HOST/license" --dart-define=SHOPEASE_GEOCODER_APPROVED=true

The native address lookup is optional and separately approved by the last flag.
Omit that flag to allow manual address correction without native lookup.
There is no real provider entitlement, key, tile host or backend provisioned in
this archive. The Phase 13 Device location diagnostic works independently.

## Interactive flow (Android device/emulator)

Sign in → Profile → Settings → Delivery location picker → Choose pin → Open map.
After map readiness, tap Use current location. Review the device precision and
accuracy, refine the pin manually if needed, and open Review or suggest address.
Type or explicitly request a suggestion and choose it only if appropriate.
Use reviewed address, then Confirm pin. Your reviewed preview is local to this
screen. Profile/checkout persistence is deferred to Phases 15/16.
