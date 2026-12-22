# ShopEase 3.1.0 — Runtime Fix 04

This is the targeted follow-up to Runtime Fix 03, using its exact complete
archive as the baseline. The December 23 supplied Windows log showed successful
dependency resolution, one compiler error and one analyzer lint, with 17
test-file compilation failures and one independent widget test failure.

## Install in your current assignment1 project

1. Stop the active Flutter process (q). Back up your assignment1 folder.
2. Extract RuntimeFix04_Patch.zip directly into
   C:\Users\Qadri Laptop\AndroidStudioProjects\assignment1 and replace matching
   files. This small patch is for Runtime Fix 03, not older releases. For a fresh
   install use RuntimeFix04_Complete.zip (contains assignment1/).
3. In PowerShell run:

       cd "C:\Users\Qadri Laptop\AndroidStudioProjects\assignment1"
       flutter analyze
       flutter test test/location_service_test.dart test/product_catalogue_test.dart
       flutter test

   No dependency constraints, lockfile, Firebase setup, product data, photos,
   map configuration, Android setup or security rules changed. No new pub get
   or clean is necessary solely for this source update.
4. When the analysis/test commands pass:

       .\Run_ShopEase_Chrome.cmd

   Keep Chrome as the target. See RUNTIME_FIX03.md for catalogue repair and
   map configuration.

## Changes

- LocationService now uses a checked type cast for the optional
  PositionPermissionPlatform capability. An interface type-test alone does
  not promote a reference whose static type is an unrelated interface.
  This preserves native Android permission handling and the single browser
  sample path. Existing tests now explicitly assert both capability values.
- The checkout route guard encloses its return in a block, resolving the lint.
- The desktop catalogue test settles the final scroll frame before checking
  the last product's hit-testability, then actually taps it and verifies the
  expected product ID opens. No product UI or production catalogue behavior
  was changed for this test issue.
- Historical SHA-256 checks remain in place and recognize this exact small
  successor changeset.

The Flutter SDK was not available in the packaging workspace. These fixes are
based on the supplied compiler and test diagnostics and source inspection.
Actual analyzer, Flutter test and browser verification still need to run on
your laptop. Because 17 test files never compiled in the supplied run, their
subsequent runtime outcomes are not yet known. No tests removed, global lint
suppression, Firebase write or GitHub push was performed.
