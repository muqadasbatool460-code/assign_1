# ShopEase 3.1.0 — Consolidated runtime and Chrome repair

This source includes all Runtime Fix 01 changes, remaining repairs reported on
22 December 2026, a Chrome target, and the safe 15-product catalogue importer.
No live Firebase configuration, rules or records are changed by installing it.
No Android desktop conversion, GitHub push, or new package upgrades are required.

## Recommended: update the restarted Phase 19 / Runtime Fix 01 project

1. Stop the Flutter session (q in its terminal) and close Android Studio.
   Back up your project directory before replacing files.
2. Extract the RuntimeFix02_Patch ZIP to a temporary directory. Copy everything
   inside it into the existing project root, next to its pubspec.yaml. Merge and
   replace matching files. Do not delete your existing folders. The patch does
   not contain your Firebase options, google-services.json, Firestore rules,
   Android config, assets, analysis_options.yaml, or pubspec.lock.
3. Open the project folder in Android Studio. Double-check that its Flutter SDK
   matches the terminal SDK (Get-Command flutter; flutter --version). The
   reported C:\flutter and D:\FlutterDev\SDK\flutter are different installs.
4. In the project PowerShell terminal run:

       flutter clean
       .\Run_ShopEase_Chrome.cmd

   This launcher resolves dependencies and starts Chrome on localhost:8085,
   not Windows desktop. It archives the recognizable generated sample counter
   test (test/widget_test.dart) if present; it leaves other tests intact. The
   backup remains in test/widget_test.dart.counter-template.bak. The launcher
   does not edit Firebase or Android configuration.

   It uses flutter.bat on PATH by default. If needed, set the verified SDK for
   this terminal before launching, e.g.:

       $env:SHOPEASE_FLUTTER = 'D:\FlutterDev\SDK\flutter\bin\flutter.bat'

   Do not use that example unless that file is present on this laptop.
5. For a quicker compiled browser preview if the debug module loader exhausts
   resources, stop the debug run and use:

       .\Run_ShopEase_Chrome.cmd --profile

   For IDE runs select Chrome (web) from the device dropdown instead of Windows
   (desktop). There is no need to run flutter create: web/index.html and the
   manifest are already included. Flutter generates flutter_bootstrap.js during
   the build. If port 8085 is occupied, use flutter run -d chrome --web-port=8086
   in the terminal. Sign in again if the browser origin changes.

## Fresh project alternative

Extract the Complete ZIP to a new directory and open its nested
ShopEase_Assignment3 folder. It contains the original Firebase project options.
If you have customized Firebase options in your existing local project, copy
those configurations instead. Flutter pub get must refresh the historical
distributed lockfile (it predates map dependencies); keep the resolved lockfile
after a successful run. Do not enforce the historical lockfile or upgrade all
dependencies. This project targets Android and Chrome, not Windows desktop.

## Catalogue data (15 demo products)

The earlier FormatException was emitted by the repository when no returned
document could be parsed as a valid product. An invalid record has no valid
name or a price that is not a finite nonnegative number of PKR (max two decimals
and <= 1,000,000,000). Do not widen the validation to hide bad prices.
The new catalogue message distinguishes this condition from a connection
failure; existing malformed records are still skipped, not silently changed.

The importer at seed_shopease_15.py creates 15 fictional, correctly formatted
products with existing ShopEase local image assets. It runs independently of
Flutter. In PowerShell, from the project root:

    py --version
    py .\seed_shopease_15.py
    py -m pip install firebase-admin

The initial dry run makes no database writes, and needs no Firebase key.
If you already have a Firebase Admin service-account key for shopease-20cd4,
use it. Otherwise, a project owner can obtain a key in Firebase Console >
Project settings > Service accounts > Firebase Admin SDK. Keep its JSON file
outside the project. Never put it in a Flutter client, share it, or commit it.
An existing authorized Application Default Credential is also supported.
Run the following only when you are ready to add the demo records:

    py .\seed_shopease_15.py --apply --project shopease-20cd4 --credentials "$env:USERPROFILE\Downloads\shopease-firebase-admin.json"

Change the example path to your actual key file. The importer checks the project
identity and atomically creates missing demo IDs only. Repeat runs preserve
existing docs and skip those IDs. It reports invalid existing demo-ID records
rather than overwriting them. Existing unrelated products are left untouched.
After import, click Retry on Home. If there are other valid products, the total
can be more than 15. Live writes were not performed by the package author.
Use the project owner's existing permissions; do not make Firestore rules public.

## Regression verification

Stop the browser session first. From the same project terminal run:

    flutter analyze
    flutter test
    flutter build web
    flutter build apk --debug

Expected acceptance: zero analyzer issues, 289 Flutter tests (288 original
plus one catalogue recovery test), and successful builds. No Flutter SDK or
Android SDK was available in the packaging environment, so these are targets,
not confirmed results. The last user's local test result was 287 passed, one
failed. The failing save helper now lets focus/keyboard animations settle,
scrolls the actual Save button to the center, asserts hit testing, and taps it;
the save assertions and all other tests remain. The remaining control-flow
lint was fixed. No global lint suppressions were added.

The source audit suite can be run on a pristine distributed snapshot with
Python + PyYAML:

    python -m unittest discover -s tools -p "check*.py"

These offline checks include dependency pins, checksum preservation, web
scaffold, seed validation, and mock import behavior; they are not substitutes
for Flutter compilation or a live Firebase connection. The source snapshot
checks are intentionally not run after local dependency resolution changes the
lockfile. No APK, live Firebase writes, published site or GitHub push.

Browser preview supports the app's web-compatible functions. Android-specific
notification behavior and native geocoding must still be verified on Android.
The existing map provider approval/consent defaults are unchanged; browser
geolocation requires permission and a secure context such as localhost.
