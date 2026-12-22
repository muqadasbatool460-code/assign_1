# Phase 03 — Home integration (Assignment 3 Step 2)

Based on the exact Phase 02 ZIP. Home already displayed a catalogue in Phase 02; now Home itself constructs the reusable ProductCatalogue and accepts the product repository and cart callback. ProductListScreen only assembles session dependencies, toolbar, host and Home; the existing greeting stream remains owner-scoped. No second Scaffold or product-fetch implementation was added.

- FutureBuilder retains one future per repository until explicit retry/refresh, ignores superseded futures and detaches on dispose. Future.sync converts synchronous repository throws into retryable error states. Repository replacement triggers a fresh read. Server-only Firestore reads remain intentional, so offline reads fail rather than silently displaying stale cache.
- Existing two-column grid (one column for narrow/large-text viewports), product names, PKR prices, image fallbacks, skipped-record notice, loading/empty/error and retry states retained. Product ID is passed to the existing detail route. A route-in-flight guard prevents rapid duplicate navigation; dependencies are captured before opening the route. Detail retry also handles synchronous errors. A generation guard suppresses stale cart completion UI when detail identity changes.
- IndexedStack and TickerMode remain unchanged. Switching tabs or returning from a detail route retains the catalogue widget and its scroll position without fetching again. An explicit refresh can reset grid scroll position. Tab state is session-local, not persisted after full process termination. Profile remains a placeholder for Phase 04.
- Authentication, Firebase project and rules, product data, cart, checkout, order transaction, dependencies and theme remain unchanged. No GitHub or Firebase deployment actions.

Historical SHA-256 manifests are retained unchanged. Older source-contract scripts were adapted to the new Home ownership and route structure. Their historical preservation checks verify original hashes except for explicitly recorded Phase 03 changes, for which both historical pre-edit and current post-edit hashes are checked. The new manifest covers all 90 Phase 02 files. This is change tracking, not independent runtime validation.

See TEST_REPORT.md for actual offline checks, prepared Flutter tests and pending device acceptance.
