# ShopEase — Map & Location Phase 10 handoff

**Status:** preparation complete, 21 December 2026. Source version stays **3.0.0+3**. No new runtime feature, plugin installation, APK, live Firebase update or GitHub operation was performed in this phase.

Read in order:
1. [Phase 10 baseline and readiness audit](docs/map_location/PHASE10_BASELINE_AUDIT.md).
2. [Provider and dependency decision](docs/map_location/PHASE10_PROVIDER_DEPENDENCIES.md) — the implementation starts with a configured flutter_map raster renderer, an explicitly controlled OpenStreetMap classroom demo, native foreground geolocation, and native reverse geocoding.
3. [Architecture, data model, permission and security design](docs/map_location/PHASE10_ARCHITECTURE_SECURITY.md).
4. [Machine-readable design contract](docs/map_location/phase10_contract.json) and [baseline hashes](docs/map_location/phase10_baseline_sha256.json).
5. [Phase 10 validation report](docs/map_location/PHASE10_TEST_REPORT.md).
6. [Original extension master plan](docs/map_location/MASTER_PLAN_v1.0.md).

The existing README and historical documentation remain unchanged for provenance. The older file `docs/phase10_intentional_changes.json` belongs to Runtime Fix 01, **not** the new Map & Location Phase 10. Do not overwrite it or confuse its hashes with this extension.

Next phase: 11, interactive map foundation. Read the provider decision and resolve the candidate dependency pair before beginning; never enable a paid service or upload a secret without the owner's authorization. Use this full source archive as the next baseline. Continue to use the existing `ShopEase_Assignment3` project, not a new Flutter project.
