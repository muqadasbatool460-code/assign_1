# ShopEase 3.1.0 — Runtime Fix 01

This repair targets the Phase 19 final source and the Windows Flutter analysis/test log dated 22 December 2026. Application version stays **3.1.0+4**; this is a corrective update, not a new feature phase.

## Install on the existing Windows project (recommended)

1. Close any running Flutter session and back up the current project.
2. Extract the **RuntimeFix01_Patch** ZIP into an empty temporary folder. Copy the contents (including `lib`, `test`, `pubspec.yaml`, `docs`, and `tools`) into the existing project's root, where its `pubspec.yaml` already exists. Merge folders and replace matching files. Do not delete the existing project folders.
3. The patch intentionally excludes `pubspec.lock`, Firebase configuration, Android configuration, and application assets. Keep your locally resolved lockfile and existing Firebase setup.
4. In Android Studio, open the existing project directory and run these commands in its PowerShell terminal **one at a time**:

   ```powershell
   flutter --version
   flutter clean
   flutter pub get
   flutter analyze
   flutter test
   flutter build apk --debug
   ```

   The target result is no analyzer issues, all 288 Flutter tests passing, and a successful Android APK build. These are acceptance targets, not results from the packaging environment.
5. Use `flutter build apk --release` only after the debug build and tests succeed. APKs are written to `build\app\outputs\flutter-apk\`.

For a fresh project, extract the complete RuntimeFix01 source ZIP into a new folder and open the nested `ShopEase_Assignment3` (the folder containing `pubspec.yaml`). The historical distributed lockfile does not contain the map dependencies; `flutter pub get` must resolve it normally. Keep the newly resolved lockfile once successful. Do not run `flutter pub upgrade --major-versions`, do not use dependency overrides, and do not enforce the inherited pre-resolution lockfile. Use the same Flutter SDK in the Android Studio settings and terminal (`Get-Command flutter`).

If the PowerShell prompt shows `>>`, press Ctrl+C once to exit the unfinished pasted command. Paste commands only, not analyzer output.

## What changed

- Exact `geolocator: 14.0.2` prevents the observed `win32` 6 vs 5 conflict with `share_plus: ^12.0.2`; the user's local solver already selected this combination. No other direct dependency was changed.
- Imported the missing `DevicePermission` declaration in the Phase 14 test.
- Addressed reported control-flow lint and async BuildContext lifecycle findings; kept existing guards and session-safety logic.
- Fixed the placement of the narrow existing Material import compatibility comment. No project-wide lint/deprecation suppression was added.
- Validated the raw HTTPS authority before Dart URI normalization, rejecting empty user info and encoded authority. Added attribution URL test cases.
- Made the map consent button and retry status layout safe for narrow screens and large text, retaining approval/consent and map functionality.
- Made widget test taps reveal controls and verify hit testing; advanced the fake clock for address lookup debounce and raster-map double-tap detection. Existing assertions and all 38 Flutter test files remain in place. These changes are intended to resolve the 22 recorded failures without disabling tests.
- Existing Firebase rules, profile and order schema, authentication, assets, Android permissions and Gradle configuration are unchanged. Map defaults remain disabled until explicitly enabled; classroom demo is not for private delivery addresses.

## Verification and limitations

The user-supplied log reported 266 passed and 22 failed Flutter tests (288 total), after dependency resolution and the initial import fix. The corrective source was built from the exact Phase 19 release ZIP, checksum `aec81fcffea27853329e02b17b643ef060617f2dfec07bbbfa3ec3a39c5d1c5a`. Local source checks and preservation manifests can be verified with:

```
python -m unittest discover -s tools -p "check*.py"
```

These checks are for the distributed source snapshot, before local Flutter dependency resolution changes its lockfile. Flutter, Dart, Android SDK and the Firebase emulator are unavailable in the packaging environment. Real Flutter analyzer, widget tests, APK build, device/GPS, tile-provider, and emulator-rules tests must be run locally. No APK, live Firebase writes, or GitHub push were performed.

If the Flutter test suite still reports failures, send the first failure stack and the final summary from `flutter test --reporter expanded` with your Flutter version; do not hide failures with flags or delete tests. Windows desktop is not a configured app target; use an Android emulator or build an APK without a device. See `docs/map_location/PHASE19_WINDOWS_BUILD.md` for additional setup.
