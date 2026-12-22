# Phase 19 — Release audit and local acceptance checklist

Date: 22 December 2026. Candidate 3.1.0+4. Prepared from the exact Phase 18
archive (264 files, SHA-256
b593c25c7410af17881c41a204bf33ea775d338d312246deca68b3eaa419c362);
CRC verified. Full source, not an incremental patch.

## Scope and version

All planned scope is present at the source level. The current request to
proceed to Phase 19 was taken as approval for the original plan's proposed
version 3.1.0+4. The only app configuration delta is pubspec.yaml's version.
The versionName/versionCode are sourced from Flutter in the existing Android
Gradle file. All 62 Dart application files and 38 Flutter test files, other
Dart fixtures, Android Gradle/manifest, resources, assets, original Firebase
client config and Firestore rules are unchanged from Phase 18. Source hashes
for all 264 Phase 18 entries are retained; 251 original entries are byte
identical, 13 original entries have intentional changes (pubspec version,
documentation, and historical source checks adjusted for this final version
and its verified preservation chain). Previous phase reports and manifests
remain historical records. No scope or UI redesign, additional map dependency,
new permission, or feature deletion occurred during packaging.

## Master-plan compliance audit

| Phase | Source deliverable | Acceptance status |
|---|---|---|
| 10 | Approved architecture, provider choices, optional pin schema, preserved baseline | Source checks pass; actual provider still needs owner approval |
| 11 | Interactive reusable map, controls, load/error/retry, theme-safe chrome | Source and fixtures preserved; actual tile loading/device UX pending |
| 12 | Explicit manual pin selection, reposition/confirm/cancel, coordinate bounds | Source and fixtures preserved; widget/device tests pending |
| 13 | Foreground device location permission and single-fix timeout | Source and fixtures preserved; real permission/accuracy matrix pending |
| 14 | GPS-assisted map and approved native reverse geocoding with reviewed address | Source and fixtures preserved; approved live provider and native behavior pending |
| 15 | Profile save/edit/remove optional pin, legacy binding compatibility | Source and reference cases preserved; real persistence/rules pending |
| 16 | Profile autofill and checkout-only override, immutable order snapshot, retry comparison | Source and reference cases preserved; actual transactions/rules pending |
| 17 | Historical read-only map, old/malformed fallback, external destination consent | Source and fixtures preserved; native launch and historic map pending |
| 18 | Privacy, session/lifecycle/cache/backup hardening, bounded cart reads, responsive UI/rules | Offline checks pass, real native/responsive/performance and rules tests pending |
| 19 | Candidate version, complete ZIP, instructions, local build helper, checksum | Source handover complete; APK and runtime acceptance blocked by missing local tools |

Original Assignment 3 requirements are tracked in the retained
[Phase 09 audit](../PHASE_09_FINAL_AUDIT.md). Catalogue, login, signup, cart,
checkout, Profile and Orders tabs, notification navigation, settings, dark
mode, sharing/email, logout and order details are retained; no new GitHub
branch/commit/release, report links or submission action were taken.

## Dependencies

Flutter SDK requirement >=3.13.0 <4.0.0 for Dart; inherited local SDK evidence
was 3.47.9 / Dart 3.13.7. Package metadata shows the exact versions exist:
flutter_map 8.3.2, latlong2 0.9.1, geolocator 14.1.2, geocoding 5.0.1. The
geocoding 5.x adapter uses the instance API. The earlier Flutter and Firebase
constraints, notification 20.0.0 pin, Android AGP 9.1.1 / Gradle 9.3.1 / Kotlin
2.4.10 / Java compile target 17 are unchanged. The package metadata review
is not a dependency solve, Gradle compatibility run or vulnerability scan.
The inherited lockfile lacks eight declared direct packages; first flutter
pub get must resolve them, and actual package/SDK compatibility must be
verified locally. No mass upgrades or dependency overrides.

References checked:
- https://pub.dev/packages/flutter_map/versions/8.3.2
- https://pub.dev/packages/latlong2/changelog
- https://pub.dev/packages/geolocator/versions/14.1.2
- https://pub.dev/packages/geocoding/versions/5.0.1/changelog
- https://docs.flutter.dev/deployment/android

## Test evidence

| Check | Actual result |
|---|---|
| Exact Phase 18 archive digest, 264 entries and CRC | PASS |
| Original Phase 18 offline suite on unmodified extraction | 237 passed |
| Existing regression cases against release version | 237 passed |
| New Phase 19 packaging, build-helper mock/negative and release-contract checks | 10 passed |
| Combined offline suite | 247 passed, zero failures |
| Catalogue seed dry-run | PASS; 8 records, no remote writes |
| JS local Rules harness syntax | PASS; syntax only |
| Build helper without Flutter SDK | PASS; exits 2 without build or success receipt |
| Full output ZIP CRC, source-byte equality, clean-extraction offline rerun | PASS |
| Flutter SDK / Dart/Android SDK and Gradle command / Firebase CLI availability | Not installed in packaging environment |
| Flutter analyzer and Flutter unit/widget tests (38 authored test files) | NOT RUN |
| Isolated actual Firestore emulator (19 cases) | NOT RUN |
| Debug/release APK, signing, install and runtime | NOT RUN; no APK included |
| Real map provider/GPS/geocoding/live Firebase/end-to-end/native performance/UI | NOT RUN |

The Python suite tests source/configuration, provenance, schema reference
oracles and synthetic fixtures. Its build-helper tests use mock subprocesses
and toy ZIPs, not executable APKs. Do not count those as actual builds.
Historical Windows output (122 Flutter tests and baseline debug/release
APK) is evidence for the original 3.0.0 project, not current 3.1.0.
No live Firebase, rules deployment, actual map/GPS request, external Google
Maps launch, provider service setup, or GitHub operation took place.

## Local release checklist — every runtime row starts pending

Run the [Windows guide](PHASE19_WINDOWS_BUILD.md) and keep complete logs and
resolved lockfile. Configure an approved provider and arrange a dedicated
test environment with owner permission. Do not submit as runtime-accepted
until each required test actually passes.

| ID | Scenario | Expected result | Status |
|---|---|---|---|
| R01 | flutter pub get + analyze + all flutter test | Dependency resolution succeeds; no analyzer issues, all real tests pass | Pending |
| R02 | Debug and release build | APKs generated; version 3.1.0/4, same package ID, correct signing for test install | Pending |
| R03 | Install, sign-up/login/logout, A/B users, revoked token | Original login; no stale account cart/profile/order/map; errors handled | Pending |
| R04 | Catalogue, detail, cart add/update/remove, price/missing product, offline retry, large cart | Exact pricing, bounded reads and old UX; no dropped rows | Pending |
| R05 | Profile edits, legacy/no-pin and malformed pin data, city/street change, save/remove/cancel | Correct metadata, binding and optional location; no stale text/pin | Pending |
| R06 | Map disabled and public demo | Typed address still works; no private demo map requests; no live GPS in demo picker | Pending |
| R07 | Approved configured tiles, map pan/zoom/recenter, load/failed retry, background/foreground | Visible attribution; explicit consent; correct marker; no automatic reopened map | Pending |
| R08 | GPS permission denied/blocked/revoked/off/approximate/precise/timeout | Manual fallback; clear estimates; one bounded sample; no background requests | Pending |
| R09 | Native reverse lookup disabled/approved, timeout, stale result, network/error, user edits | Explicit suggestion only; no silent field replacement | Pending |
| R10 | Saved-profile autofill and edited checkout, checkout only pin, text-only order | Correct user-reviewed snapshot without updating profile | Pending |
| R11 | Place order with changing cart/catalogue and ambiguous retry; history and notification | Atomic successful attempt, same-ID retry, no duplicate notification, correct destination | Pending |
| R12 | Order history after profile edit, old/no/malformed pin, external Maps consent/failure | Exact old address/pin; read-only; confirmation before third-party launch | Pending |
| R13 | Persistent selected tabs, theme toggle/restart, share/contact, logout | Original behavior, accessible controls and branded UI | Pending |
| R14 | Small screens, landscape, keyboard, large fonts, both themes | No overflow; map attribution, interaction and content readable | Pending |
| R15 | Local Rules 19 cases + project owner policy cases | Required allow/deny results, no cross-account access or order mutation | Pending |
| R16 | Merged Android manifest/cache/backup & location permission audit | Foreground only; no unexpected permissions/cache; inspect upgrade behavior | Pending |
| R17 | Provider quota/terms/cache, external URL and offline restart | Approved private policy and memory cache; reconnect required; no fabricated location | Pending |
| R18 | Sign-off, backup and Firebase review | Owner reviewed compatibility, rollback, test evidence and security limitations | Pending |

All pending rows are release gates for claiming runtime acceptance,
not features silently omitted from the source. No emulator or phone is needed
to compile; one is required to observe native functions. Native rule behavior
requires the Rules emulator. For real delivery maps, a private approved tile
endpoint and optional approved geocoder must be supplied. See the
[Firebase migration and rollback guide](PHASE19_FIREBASE_HANDOVER.md).

## Release delivery and known limitations

The package includes full prior phase history, source, assets, tests and
configuration. Original wrapper scripts/JAR absent; restore trusted local
wrapper if needed. No regenerated lock, local.properties, keystore,
service-account file, APK, .dart_tool, build or node_modules is included.
Private original Firebase client config is retained; no Admin credentials or
provider keys added. Release config uses debug signing only; no production
security guarantee. Cache policy changes do not securely erase data from
older installed versions. The client is an assignment/demo, not a payment
or courier-tracking system.

The outer archive SHA-256 must be calculated after packaging (and delivered
separately) because an archive cannot contain its own final digest. The
included per-file Phase 18 manifest + exact changes document verify lineage.
Keep the original Phase 18 ZIP for rollback and the new source separately.
