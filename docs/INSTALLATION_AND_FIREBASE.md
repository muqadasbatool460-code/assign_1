# ShopEase v3.0.0 — historical installation and Firebase setup

> For the 3.1.0+4 map/location release candidate, follow the [Phase 19 Windows build guide](map_location/PHASE19_WINDOWS_BUILD.md) and [Firebase handover](map_location/PHASE19_FIREBASE_HANDOVER.md). The instructions below describe the original release, not the latest dependency and rule setup.

## 1. Install development tools (Ubuntu or Windows)

Install Android Studio, its Flutter/Dart plugins, and the actual Flutter SDK from https://docs.flutter.dev/install. Use a stable SDK providing Dart >=3.13.0 <4.0.0 and compatible with the retained legacy Android DSL/Kotlin flags. The Android build tools are configured for Flutter 3.50's published minimums (AGP 9.1.1, Gradle 9.3.1, KGP 2.4.10). The actual SDK/package combination must be built and tested locally; no build was executed during packaging. Install JDK 17 or a compatible later JDK (Android Studio's bundled JDK is an option), Android SDK Platform matching the selected Flutter compile SDK (at least 35), SDK build-tools, platform-tools, command-line tools, and the NDK version requested by Gradle. Configure PATH for Flutter. See https://docs.flutter.dev/platform-integration/android/setup.

Extract the archive; open the `ShopEase_Assignment3` folder containing `pubspec.yaml`, not its android subfolder. Do not replace the app with a new Flutter project. In the Android Studio terminal run:

```sh
flutter --version
flutter doctor -v
flutter doctor --android-licenses
flutter devices
```

Resolve reported Android/Flutter errors. Start an Android emulator (API 33+ to test permission) or connect a USB-debug-enabled Android phone and authorize the computer. On Linux use `python3` if `python` is unavailable; on Windows use `py -3` if needed.

## 2. Source archive verification and wrapper recovery

Optional offline checks must be run on the original extracted source, before changing files or resolving packages. Python 3, PyYAML and Pillow are required:

```sh
python -m pip install PyYAML Pillow
python -m unittest discover -s tools -p 'check*.py' -v
python tools/seed_products.py
```

These checks are not Flutter tests. The last command is a dry run and never accesses Firebase. The original source omitted `android/gradlew`, `android/gradlew.bat`, and `android/gradle/wrapper/gradle-wrapper.jar`. Flutter normally provisions these during Android builds. If still missing, generate a separate temporary Flutter Android project or use the trusted wrapper artifact directory in your installed Flutter SDK (`bin/cache/artifacts/gradle_wrapper`, if present). The source directory supplied to the following helper must contain all three wrapper files at the expected relative paths:

```sh
python tools/restore_gradle_wrapper.py /path/to/trusted/android-or-wrapper-directory
```

The helper validates the local JAR structure, copies only missing wrapper files, and preserves `gradle-wrapper.properties` and all app configuration. If the temporary project does not contain the wrapper, run its Android build first to provision the files. Never download a wrapper JAR from an arbitrary source. On Linux, ensure `android/gradlew` is executable. Do not run `flutter create .` over ShopEase. Android Studio/Flutter creates `android/local.properties` with machine-specific SDK paths; do not copy another computer's file.

## 3. Resolve and test

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

The bundled `pubspec.lock` is the inherited starting lockfile and does not yet contain the four newer direct plugins. Initial `flutter pub get` is required; do not use `--enforce-lockfile` on that first run. Keep the newly resolved lockfile with your locally tested project. The offline provenance checks are for the distributed archive and will report changes to files such as the lockfile after resolution. Do not skip analyzer errors or failing Flutter tests. A test account and Firebase connectivity are needed for the end-to-end app workflow.

## 4. Configure Firebase (existing project only)

Project: `shopease-20cd4`. Android application ID: `com.example.assignment1`. Existing `android/app/google-services.json` and `lib/firebase_options.dart` are already included. No additional Firebase project is required. Verify the Android app registration matches these files. If the owner rotates configuration, obtain updated files from that same project. Never put service-account credentials in the app or ZIP.

In Firebase Console, using authorized access:

1. Select the existing project and open Authentication > Sign-in method. Enable Email/Password if not already enabled. Do not remove existing users.
2. Open Firestore Database. Verify it is initialized. If it is not, choose a suitable region with the owner. Do not enable unrestricted test-mode rules on an existing shared project.
3. Compare the current rules and data schema to the included `firestore.rules` (reference). The reference rules are intentionally not connected to the normal `firebase.json`; no deployment occurs automatically. Review existing collections, legacy metadata and other clients before any production rule change. First use isolated tests below. An authorized owner may then merge the appropriate rules with their existing rules and publish them through the Console. Do not replace unrelated rules blindly.
4. Use a test user. Signup should create `users/{uid}` with `name`, `email`, `createdAt`. Profile merges `phone`, `city`, `address` and name, preserving email/time. Cart uses `users/{uid}/cart/{productId}`; checkout writes `users/{uid}/orders/{orderId}` with immutable order snapshots and clears purchased items atomically. Check these paths in the Console after testing.
5. Existing products must have document IDs and `name` (string), `description` (string), `price` (number, PKR), `imageUrl` (HTTPS URL or included asset path). If the catalogue is empty, manually create the eight sample documents described in `data/products_seed.json`, using `id` as the document ID, not a required field. Or use the explicit opt-in administrator script: `python -m pip install firebase-admin`, set authorized ADC outside the project, then `python tools/seed_products.py --apply --project shopease-20cd4`. This creates missing IDs only and never overwrites existing products. Do not run it without the project owner's authorization.
6. If reads/writes fail with permission-denied, verify the authenticated UID, exact paths, rules, and network. Do not open the whole database. If products are absent, the app correctly shows No products yet. The sample illustrations are bundled, not automatically inserted into Firestore.

## 5. Optional isolated Firestore rules tests (not run in packaging)

Install a compatible Node.js, Java and Firebase CLI locally (https://firebase.google.com/docs/emulator-suite/install_and_configure). Install the isolated test dependencies and run from the project root:

```sh
npm install --prefix tools/rules_tests
firebase emulators:exec --only firestore --project demo-shopease-a3 --config firebase.emulator.json "node --test tools/rules_tests/rules.test.mjs"
```

The demo project and explicit localhost configuration avoid live writes. The four test groups exercise anonymous/owner/other-user rules, profile metadata, cart bounds, immutable orders and atomic rejection of invalid batches. The test script refuses a missing or nonlocal emulator address. It clears only the demo emulator's data. These tests do not run the Flutter app or verify server-authoritative order pricing. No Firebase credentials are needed for this isolated test. Never use a real project ID with the emulator test command. The normal live Firebase configuration is unchanged.

## 6. Build and install an APK

After local tests and dependency resolution succeed:

```sh
flutter build apk --debug
flutter build apk --release
```

Expected outputs: `build/app/outputs/flutter-apk/app-debug.apk` and `build/app/outputs/flutter-apk/app-release.apk`. The release currently uses debug signing, suitable for assignment/device testing only; use proper signing before wider distribution. To install on a connected authorized device: `flutter install` or `adb install -r build/app/outputs/flutter-apk/app-release.apk`. A signature mismatch may require uninstalling the old app, which deletes its local preferences and cached data; do not uninstall without considering that loss. The Firebase account and remote cart/order data remain on the server. Version name 3.0.0, version code 3. Once built, the manual requires an APK named `shopease-<rollno>-v3.0.apk`; replace the placeholder with your actual roll number. No APK was generated in the packaging environment.

For real support-email testing, supply `--dart-define=SUPPORT_EMAIL=your-email@example.com` to flutter run/build; the manual's default is a fictional address. Use a test device with an email app and a share target installed.

## 7. Acceptance and submission

Follow the detailed manual-to-code and device matrix in `PHASE_09_FINAL_AUDIT.md` and `PHASE_08_AUDIT.md`. The five commits, assignment-3 branch, PR, release v3.0, one-page PDF with actual GitHub links, and classroom submission remain intentionally deferred. No GitHub operation is included in the build steps.
