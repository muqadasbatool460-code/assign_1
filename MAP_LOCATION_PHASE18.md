# ShopEase — Phase 18 security, privacy, performance and UI audit

Full verified Phase 17 source extended. The app remains 3.0.0+3; version
release and handover are reserved for Phase 19. No GitHub push or Firebase
deployment is included.

See [audit](docs/map_location/PHASE18_AUDIT.md) and
[test report](docs/map_location/PHASE18_TEST_REPORT.md) for evidence, changes,
limitations and acceptance steps.

## Changes to behavior

- An opened map is stopped when Android moves the app to hidden, paused or
  detached. On return, tap Open map again. The confirmed/reviewed draft
  remains local; current GPS requests still cancel when appropriate.
- Private configured maps use memory-only tile rendering (no built-in
  persistent tile cache). Demo/public landmark tiles retain their bounded
  cache for the public provider's policy. A provider must permit the private
  cache policy before it is configured.
- Firestore persistent disk caching is disabled at startup to reduce local
  storage of customer addresses and pins. In-process cached snapshots can
  still display while offline. After restarting offline, reconnect to load
  account data instead of relying on a previous disk cache. Android backup
  and device-transfer exclusion rules are included.
- Cart and location routes use their original authenticated session. Old
  in-flight responses cannot replace the UI of another account; a changed
  scope closes the private view. No new permission prompt is requested upon
  app resume.
- A final permission check occurs before acquiring a device fix; revocation
  stops acquisition. Map status/attribution and controls are constrained
  for narrow, large-text light/dark layouts.
- Cart loading limits parallel product reads to 12 per batch. All items,
  unavailable-row handling, pricing and checkout transaction remain intact.
- New order writes reject blank delivery name/city/street under the audited
  reference rules. Existing order reads and text-only orders remain
  compatible. Rules are NOT deployed.

## Upgrade privacy note

Old app versions may already have persisted Firestore data or map tiles.
The new settings prevent new configured persistent caching; they are not a
secure eraser and do not automatically delete an existing cache or pending
writes. After confirming all previous changes are synchronized and orders
are recorded, a user may clear the app's local data/reinstall for a fresh
cache (this signs out and resets local preferences). Do not delete a live
Firestore document or overwrite live rules for cache cleanup.

## Run the local acceptance commands

Open the extracted ShopEase_Assignment3 folder in Android Studio; keep the
local SDK and signing settings. In the project terminal:

    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug
    flutter build apk --release

The inherited lockfile must be resolved by your Flutter SDK. No new
dependency version is introduced this phase. Setup for private approved
tile and address providers remains in MAP_LOCATION_PHASE14.md.

Isolated Firestore rules tests (local emulator only; Java, Node, Firebase CLI
and npm packages required):

    npm install --prefix tools/rules_tests
    firebase emulators:exec --only firestore --project demo-shopease-a3 --config firebase.emulator.json "node --test tools/rules_tests/rules.test.mjs"

Never use the live project ID with the emulator suite. See the audit for
the required actual runtime/device acceptance matrix. The authoring
workspace could not run Flutter, Android or the emulator, so the ZIP is an
audited source delivery, not a device-certified release or APK.
