# Phase 00 — Baseline audit and preparation

Input: `assign_1-main.zip` (archive comment: 2d877fd206c97aee4f40d7f9d1e0c45ba0126613). Assignment reference: `SMD_Assignment3_Student_Manual(2).pdf`, especially Appendix B (p. 20).

## Baseline

The provided application has four screens and implements Assignment 1 only. `ProductListScreen` displays a Firestore user greeting, a placeholder, and logout. There is no catalogue, cart, checkout, or order implementation. The manual presupposes those Assignment 2 features and allows Flutter equivalents to the five Java steps. Phase 01 will supply the missing prerequisites. No unrelated features or Assignment 3 navigation were introduced in this preparation phase.

## Source map

| Path | Responsibility |
|---|---|
| lib/main.dart | Firebase initialization, Material 3 theme, splash entry |
| lib/firebase_options.dart | Original Android/web Firebase configuration (unchanged) |
| lib/screens/splash_screen.dart | 1.5 second splash and authentication routing |
| lib/screens/login_screen.dart | Sign in, validation, password recovery |
| lib/screens/sign_up_screen.dart | Registration and Firestore profile creation |
| lib/screens/product_list_screen.dart | Greeting, placeholder, protected entry, logout |
| lib/utils/auth_validators.dart | Shared unchanged form-validation rules |
| test/ | Firebase-independent unit and widget tests |
| tools/check_baseline.py | Offline source/configuration tests |

## Changes made

- Main Android manifest: Internet permission for release builds; launcher label ShopEase. Android package, activity and SDK settings preserved.
- `pubspec.yaml`: meaningful description and Dart constraint aligned with the supplied lockfile (`>=3.13.0 <4.0.0`); no dependencies upgraded and version remains 1.0.0+1. The lockfile remains byte-identical.
- Authentication: shared validation functions preserve prior messages and acceptance rules, duplicate login/signup guard, mounted check before showing snackbars, unexpected password-reset exception feedback, and registration input capture before asynchronous work to avoid disposed controllers or inconsistent profile values.
- Splash: cancel the navigation timer when disposed.
- Landing page: guard against malformed profile name types and report logout exceptions instead of letting them escape.
- Added five validator unit tests and three authentication form/navigation widget tests. Added ten executed Python source/configuration checks.
- Added user-scoped Firestore rules reference; deliberately not configured for automatic deployment. No production security rules were changed or verified.
- Added setup documentation and test report.

## Preserved contracts

- Project `shopease-20cd4`; Firebase Android application and package `com.example.assignment1`.
- Auth email/password and password reset; Firestore profile document `users/{uid}` with `name`, `email`, `createdAt` server timestamp. No password storage in Firestore.
- Splash, login/signup, logout and authenticated landing routes. Existing name/email/password validation rules and navy/orange design remain intact.
- Android Gradle plugin 9.1.0, Gradle 9.3.1, Kotlin plugin declaration 2.4.0, Java source/target 17; preserved rather than speculatively upgraded or downgraded. Compatibility must be verified with the actual SDK.

## Remaining limitations and decisions

- Flutter/Dart, Android SDK, adb, and Gradle are absent from the audit environment, so actual build/runtime behavior is unverified. Java 21 is installed, but it does not provide the missing SDKs. Original wrapper scripts/JAR are absent; recovery steps in README.
- Live Firebase authentication, registered accounts, Firestore data and deployed rules are not accessible or verified. No network calls or writes to Firebase were attempted.
- Signup authentication creation and Firestore profile creation are separate operations. If the second fails, an Auth account may already exist. Existing behavior is preserved rather than automatically deleting an account. Profile recovery should be addressed/tested during profile implementation. The app still contains a placeholder, as expected.
- The Firestore reference is intentionally conservative: user document create/read/update for that user only; other paths and deletes denied. It is NOT a complete Assignment 3 ruleset and should not be deployed over existing rules without review.
- The original build uses debug signing in the release variant; suitable only for local assignment testing until release configuration is decided.
- Only Android platform project files are included; web Firebase options exist but there is no web runner. Android remains the target.
- No Git branch, commit, push, pull request, release, or remote modifications were performed. The original ZIP remains untouched.
