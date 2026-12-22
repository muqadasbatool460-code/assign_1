# ShopEase — Phase 11 interactive map foundation

**Implementation stage:** map preview, not delivery location selection. Application version remains 3.0.0+3 until release Phase 19. No GPS permission, Firebase writes/reads from map, new navigation tab, new backend, or GitHub activity.

Start here: [Implementation and setup](docs/map_location/PHASE11_IMPLEMENTATION.md) and [test report](docs/map_location/PHASE11_TEST_REPORT.md). Continue from this full source archive for Phase 12.

Windows Android Studio: open the directory containing pubspec.yaml; preserve your own local.properties, signing files, local SDK and generated Gradle wrapper. Run `flutter pub get` (the distributed lock is still the original starting lock), then `flutter analyze`, `flutter test` and `flutter build apk --debug`.

To exercise the classroom demo, run:

    flutter run --dart-define=SHOPEASE_MAP_MODE=demo

Without a phone/emulator you can still build:

    flutter build apk --debug --dart-define=SHOPEASE_MAP_MODE=demo

Sign in, then **Profile → Settings → Map preview → Open map**. For a standard no-flag build the preview deliberately says Map unavailable; build configuration is disabled by default. Demo is synthetic/public-location demonstration only, not personal delivery addresses; no device position is requested. Live customer use requires an explicitly approved configured tile provider. Existing application features continue without maps.
