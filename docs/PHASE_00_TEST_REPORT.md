# Phase 00 test report

## Executed offline checks

Ten tests in `tools/check_baseline.py` passed. These verify source contracts and file/configuration consistency, not execution of the Flutter app.

test_android_package_identity (__main__.BaselineChecks.test_android_package_identity) ... ok
test_authentication_source_contract (__main__.BaselineChecks.test_authentication_source_contract) ... ok
test_brand_and_navigation_entry (__main__.BaselineChecks.test_brand_and_navigation_entry) ... ok
test_configuration_parses (__main__.BaselineChecks.test_configuration_parses) ... ok
test_dart_import_paths (__main__.BaselineChecks.test_dart_import_paths) ... ok
test_firebase_project_identity (__main__.BaselineChecks.test_firebase_project_identity) ... ok
test_launcher_and_native_resources (__main__.BaselineChecks.test_launcher_and_native_resources) ... ok
test_reference_rules_not_configured_for_deployment (__main__.BaselineChecks.test_reference_rules_not_configured_for_deployment) ... ok
test_release_internet_and_launcher (__main__.BaselineChecks.test_release_internet_and_launcher) ... ok
test_sdk_and_direct_dependencies (__main__.BaselineChecks.test_sdk_and_direct_dependencies) ... ok

----------------------------------------------------------------------
Ran 10 tests in 0.052s

OK

## Prepared tests (not executed)

- `test/auth_validators_test.dart`: five unit test cases covering email acceptance/rejection, name validation, password length, password confirmation.
- `test/auth_forms_test.dart`: three widget test cases covering invalid login, invalid registration, and login/signup navigation. These use invalid input or navigation only and should not require Firebase initialization.

## Blocked validation

| Check | Status | Reason |
|---|---|---|
| flutter pub get | Not run | Flutter SDK missing |
| dart format | Not run | Dart SDK missing |
| flutter analyze | Not run | Flutter SDK missing |
| flutter test | Not run | Flutter SDK missing |
| flutter build apk | Not run | Flutter/Android SDK missing |
| Device/emulator smoke test | Not run | Android SDK/adb unavailable |
| Live Firebase auth, profile reads/writes, reset email | Not run | No live Firebase testing environment |
| Firestore rules evaluation | Not run | Firebase emulator/live rules unavailable |

Run the commands in README on the actual Flutter development machine. Verify registration, successful login, invalid credentials, password reset, session routing on restart, greeting, and logout (Back must not restore protected screen). Test in a release build as well to validate network access. Check live security rules using test accounts without modifying production data or deploying unreviewed rules.
