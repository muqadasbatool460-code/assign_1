# ShopEase — Phase 13 device location foundation

Source version remains **3.0.0+3**. This is the complete Phase 12 project extended
with an Android, user-initiated device location flow. See
[Phase 13 implementation](docs/map_location/PHASE13_IMPLEMENTATION.md) and
[test report](docs/map_location/PHASE13_TEST_REPORT.md).

## Build and test locally (Windows)

Open the extracted ShopEase_Assignment3 directory containing pubspec.yaml.
Keep your local SDK and machine-specific Gradle properties/signing configuration.
From the project root:

    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug

For classroom map testing only, optionally add --dart-define=SHOPEASE_MAP_MODE=demo.
Device location is independent of map mode and works without a tile provider
once Android grants location access. No real GPS coordinates are transferred to
the classroom map. Dependency resolution has not been executed in the authoring
workspace. Keep the regenerated lock locally and do not enforce the inherited lock.

On an Android phone or emulator, sign in → Profile → Settings → Device location.
Tap **Use current location** to start. Android can grant approximate or precise
access, deny access, or require a settings change. Review the one-time sample and
accuracy, clear it or use the manual map picker. Text-only address entry is always
available in the existing Profile and Checkout workflows.

Do not expect a map marker to move to your GPS fix yet: integration, address
assistance and explicit map confirmation are Phase 14. Profile and order saving are
later phases. No GPS use on startup, no tracking, no background location request,
no Firebase writes and no GitHub activity.
