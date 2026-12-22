# Phase 19 — Windows installation and Android APK build

Target: ShopEase version 3.1.0+4. You can compile the app without connecting a
phone, downloading an emulator image or installing Visual Studio. You need
Flutter, Android Studio/SDK, the compatible JDK and enough disk/network for
package and Gradle dependencies.

The previous Windows environment reported Flutter 3.47.9 with Dart 3.13.7
and Android SDK 37.0.0; the baseline APKs compiled there. This is historical
evidence, not verification of the new map plugins. Retain your working SDK
initially. Do not mass-upgrade dependencies or bypass validation to hide
actual failures. Keep a backup of the prior installed project.

## 1. Extract and open the correct project

1. Close the old project in Android Studio. Keep it unchanged as a backup.
2. Extract the complete final ZIP into a NEW folder, for example
   `C:\Users\Qadri Laptop\AndroidStudioProjects\ShopEase_Map_v3_1`.
3. In Android Studio select **File > Open** and choose the extracted
   `ShopEase_Assignment3` directory containing `pubspec.yaml`, `lib`,
   `android` and `test`. Do not select the nested android directory.
4. Verify `pubspec.yaml` contains `version: 3.1.0+4`. The Android ID
   `com.example.assignment1` and Firebase project `shopease-20cd4` are
   unchanged. Do not generate a new app over this directory.
5. Confirm Android Studio's Flutter SDK location matches the SDK used in
   PowerShell (the earlier logs showed two paths). In the project terminal:

```powershell
Get-Location
where.exe flutter
flutter --version
flutter doctor -v
```

Resolve Flutter/Android toolchain errors and accept Android licences when
required. Visual Studio's missing Windows desktop toolchain is irrelevant for
Android. Do not choose Windows desktop in the run device selector. Use the
Android SDK/NDK required by the actual build; no emulator needed for APK builds.

## 2. Verify distribution before resolving dependencies (optional)

The ZIP contains the full historical SHA-256 chain. Use Python 3.10 or newer, PyYAML and
Pillow on the unmodified extracted tree:

```powershell
py -3 -m pip install PyYAML Pillow
py -3 -m unittest discover -s tools -p 'check*.py' -v
py -3 tools/seed_products.py
```

The seed command is a dry run only. The archive-integrity checks intentionally
look at the original lock and source hashes; after flutter pub get rewrites the
stale lock, rerun provenance on a fresh extraction rather than changing tests
to pretend your working copy is original. Keep the actual resolved lockfile
with your locally tested source. No live service is touched by these checks.

## 3. Restore local wrapper only if necessary

The inherited archive does NOT contain gradlew, gradlew.bat or the Gradle
wrapper JAR. Flutter generally provisions them on an Android build. If it
does not, copy ONLY these three missing files from the trusted wrapper in
your existing working ShopEase project or the installed Flutter SDK, or from
a temporary Android project created by your installed SDK. For example from
the previous working project (adjust path if needed):

```powershell
py -3 tools/restore_gradle_wrapper.py "C:\Users\Qadri Laptop\AndroidStudioProjects\ShopEase_Assignment3\android"
```

The helper validates the JAR structure and refuses to overwrite existing
wrapper files. Do not copy local.properties, build artifacts, any signing
key, or old Gradle build files into the new directory. The retained wrapper
properties select Gradle 9.3.1; Android Gradle Plugin 9.1.1, Kotlin 2.4.10 and
Java 17 compile target are unchanged. Flutter may print deprecation/future
support warnings. If the build fails, use its actual error, not an indiscriminate
upgrade. The retained Android legacy Kotlin/DSL settings still need the
actual installed Flutter version to support them.

## 4. Resolve, test and compile (no phone required)

Run the following in the root project terminal. Start with demo mode to
enable the public-landmark map preview. For an ordinary text-only build omit
the flag (defaults to disabled). The helper below builds both modes only as
chosen, never connects to a device.

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug --dart-define=SHOPEASE_MAP_MODE=demo
flutter build apk --release --dart-define=SHOPEASE_MAP_MODE=demo
```

There is no need for flutter clean on a fresh extraction. The old lockfile
predates eight direct packages (shared_preferences, share_plus, url_launcher,
flutter_local_notifications, flutter_map, latlong2, geolocator and geocoding); resolve it normally. Do not use --enforce-lockfile for this first
resolution. If pub get reports newer versions outside constraints but
finishes with Got dependencies!, that is informational. Read actual errors
if any. Do not use flutter pub upgrade --major-versions. Check and record
the locally resolved versions after pub get.

Alternative single local command (Python 3.10 or newer; the Flutter CLI runs normally):

```powershell
py -3 tools/local_release.py --map-mode demo
```

For a specific SDK, use e.g.
`py -3 tools/local_release.py --map-mode demo --flutter "D:\FlutterDev\SDK\flutter\bin\flutter.bat"`.
If no Python Launcher is installed, replace py -3 with python.
The helper runs actual version, dependency resolution, analyzer, Flutter
tests, debug and release APK builds in sequence; stops at the first error;
checks APK ZIP integrity; writes a fresh timestamped JSON receipt under build
only after all commands return successfully. The receipt is not a device,
signing, Firebase or provider test result. Do not use its simulated offline
unit tests as proof of a real build.

After successful compilation, files are:
- `build\app\outputs\flutter-apk\app-debug.apk`
- `build\app\outputs\flutter-apk\app-release.apk`

```powershell
Get-Item build\app\outputs\flutter-apk\app-release.apk
Get-FileHash build\app\outputs\flutter-apk\app-release.apk -Algorithm SHA256
```

Use Android Studio **Build > Analyze APK** (or your installed SDK's aapt/
apkanalyzer) to inspect the APK's package, versionName 3.1.0, versionCode 4,
permissions and manifest. Ensure no background/FGS-location permission appears.
The current release build signs with your debug key, not a production key.
Build and install on the same machine/key if updating an old student build.
Do not distribute as a production signed release. A successful compile proves
only compilation, not map/GPS/Firebase runtime behavior.

## 5. Real map build (separate configuration required)

Demo mode is not a private delivery provider; do not navigate to personal
delivery addresses. To test full pin save/select/GPS review with a real
provider, read [user/provider guide](PHASE19_USER_GUIDE.md). Build again with
its approved configured flags, retaining the same version for local evaluation.
Each build can overwrite the previous same-named APK in build outputs.
If retaining different variants, copy and name them separately *after*
checking each result. Map build flags are compile-time; changing them requires
rebuild, not hot reload. The source does not provision a service.

## 6. Install only when you are ready

Later, use an existing Android device or emulator with network and Android
API 33+ for notification and permission acceptance. Enable USB debugging
only on your own test device and authorize the computer. For a local test:

```powershell
flutter devices
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

If adb is not on PATH, use platform-tools/adb from your Android SDK.
Alternatively transfer the APK to your own phone and open it with the system
installer. A mismatched signing key may block updates. Do not uninstall the
previous app or clear data without confirming previous writes were synced;
this can lose local state/sign-in/theme. Server data does not vanish just
because you remove the local install. Test with synthetic accounts/addresses
and follow the release audit. No phone is needed for steps 1–5, but an actual
device/emulator is needed to validate native runtime.

Official Flutter references:
- https://docs.flutter.dev/platform-integration/android/setup
- https://docs.flutter.dev/deployment/android
- https://docs.flutter.dev/reference/flutter-cli
