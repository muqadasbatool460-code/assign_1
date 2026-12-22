# Phase 18 test report

## Executed offline

| Check | Result |
|---|---|
| Phase 17 input ZIP CRC, exact SHA-256 and 255 files | PASS |
| Prior offline suite | 223 passed |
| New Phase 18 offline source/configuration/reference checks | 14 passed |
| Combined suite | 237 passed, zero failures |
| Phase 17 source integrity | 224 byte-identical original files; 31 documented intentional changes |
| Catalogue seed dry run | PASS; eight products, no remote access |
| Firestore JS harness syntax | PASS; syntax only |
| Output ZIP CRC / byte comparison / clean-extraction rerun | PASS |

Commands from project root:

    PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tools -p 'check*.py' -v
    python3 tools/seed_products.py
    node --check tools/rules_tests/rules.test.mjs

These are offline checks of source, schemas/reference oracles, XML/JSON
configuration, provenance and the JS syntax. They are not executed Dart
tests or actual Firestore rules/device tests.

## Authored automated coverage (requires local tools)

- 17 new Flutter unit/widget cases in test/phase18_hardening_test.dart
  (6 unit, 11 widget including both brightness cases): private cache
  policy, disabled provider, permission revocation, bounded concurrency,
  stale session, batch error, map lifecycle/reopen/duplicate actions,
  inactive permission overlay, narrow large-text light/dark layout,
  original session scope of cart and settings/map/GPS routes, late lookup.
- 4 new isolated rules cases, 19 total: cross-account query isolation,
  trimmed nonblank required order address fields, legacy malformed
  optional pin owner reads and immutable history, numeric bounds.
- All previous Flutter tests retained; only the permission fake was
  updated to reflect native permission state after a request, and earlier
  source/provenance checks updated to require the audited behavior and
  exact hash-change lineage. No previous test cases removed.

## Not executed — release blockers

Flutter/Dart, Android SDK/Gradle build tooling and Firebase CLI/emulator
are not installed here. Rules npm dependencies are also absent. The
workspace cannot run dependency resolution, Dart formatting/analysis,
Flutter unit/widget tests, emulator Rules tests, native APK generation,
physical device UI/GPS/permission/notification/provider behavior or
measured performance. No analyzed/build-passed/device-passed claims.
Earlier Windows 122 Flutter tests passed before the map extension, not
as evidence for this revision. See PHASE18_AUDIT.md for actual local
acceptance matrix. No live Firebase operations, rule deployment, external
Maps launch, real location collection, live tile request or GitHub push.

Phase 19 remains final release packaging and handover; do not declare
runtime acceptance until the outstanding commands and authorized tests
are executed.
