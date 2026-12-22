# Runtime Fix 01 — first Windows Flutter validation

User's actual run: Flutter 3.47.9, Dart 3.13.7, Android SDK 37. Dependency resolution succeeded. Analyzer found 42 issues (4 errors, 38 informational notices). Test run ended +99 -15, including two test-file compilation failures; not all planned tests could run.

Changes:
- Align notification adapter with named initialize/show API, pin plugin 20.0.0 to match documented API. The user's log reports 19.5.0 despite named signatures; cause of this discrepancy cannot be confirmed without examining their local pub cache. Explicit version/API pairing avoids relying on that mismatch.
- Fix returned-Future assertions for cart refresh, catalogue retry, and product detail retry. Make order history retry explicitly synchronous too.
- Scope checkout widget-test scroll operations to the outer scroll view, including the cart-to-checkout test; use a key for checkout PopScope. Assertions retained.
- Correct seven reported curly-brace lints. Preserve legacy Flutter Material imports with import-specific deprecation suppression until a coordinated UI/plugin migration; no global disabling of lint rules.
- Preserve original branding, application version 3.0.0+3, Firebase project and rules, local configuration, and all test cases. Previous check scripts updated only for changed source contracts and intentional provenance.

Install the overlay into the existing root (the directory containing pubspec.yaml), replacing matching files. Do not delete your local Android configuration or overwrite the regenerated pubspec.lock. Then run `flutter clean`, `flutter pub get`, `flutter analyze`, and `flutter test`. Do not run dependency major upgrades. Test on Android after these pass.

This patch has not been compiled or run with Flutter in the authoring environment; Android and Firebase runtime validation remain pending. No GitHub or live Firebase changes.
