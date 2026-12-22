# ShopEase — Phase 12 manual delivery location picker

Application version remains **3.0.0+3** pending final release Phase 19.
This is the complete Phase 11 source extended with a manual selection route, not an APK or patch. See [implementation and setup](docs/map_location/PHASE12_IMPLEMENTATION.md) and [test evidence](docs/map_location/PHASE12_TEST_REPORT.md).

## Test on Windows / Android Studio

Open the extracted ShopEase_Assignment3 folder containing pubspec.yaml.
Keep your own machine-specific local.properties and signing configuration. With your existing working Flutter SDK, run:

    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug --dart-define=SHOPEASE_MAP_MODE=demo

A device/emulator is not needed for compilation, but is needed for interactive Android verification. If one is available:

    flutter run --dart-define=SHOPEASE_MAP_MODE=demo

Sign in → Profile → Settings → Delivery location picker → Choose pin → Open map.
Explore **public landmarks only** in demo mode. Tap a location, tap again to move it,
or pan and use the center control. Review latitude and longitude. Confirm demo pin,
then edit, cancel or clear the preview. Existing Map preview remains separate.
The preview does not change your delivery address or orders; it disappears when closed.

Maps remain disabled without an explicit build mode. See Phase 11's approved provider
setup for real selection. No location permissions, automatic GPS or geocoding yet.
No changes to Firebase data or GitHub. The inherited lockfile is not newly solved;
run pub get locally rather than enforce the old lock.
