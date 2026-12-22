# Phase 02 — Bottom navigation

Manual Step 1 (pages 4–6) and Flutter Appendix B (page 20): Home/Profile destinations, shared app bar, safe tab switching, default Home, selected tab retained after rotation, cart and logout still available.

- `ProductListScreen` remains the authenticated route used by Splash, Login and Sign Up. It owns the Firebase-backed services, greeting stream, toolbar actions and tab controller. It rejects a missing session, guards repeated login redirects, and resets the tab controller and keyed host for a different user on rebuild.
- `MainNavigationHost` uses a single Material 3 Scaffold and NavigationBar, with a two-child IndexedStack. No routes are pushed for tab switching. The mounted catalogue future and scroll state are retained, and hidden-tab tickers are paused. The navigation indicator uses the existing orange secondary color; no theme/dependency changes.
- `HomeScreen` wraps the existing greeting and catalogue. The host supplies `ProductCatalogue` so the existing shopping UI stays visible at every phase. This deliberately differs from the manual's temporary empty Home placeholder: removing working products would regress Phase 01C. Phase 03 will complete moving catalogue ownership into Home and verify product navigation/refresh and tab switching.
- `ProfileScreen` is a placeholder, as required at Step 1. Form and Firestore profile edits are scheduled for Phase 04. Settings, notifications and bonus Orders remain deferred.
- Cart and checkout still use their existing repositories, transaction, error/retry and confirmation. An optional cart callback selects Home only when a successful checkout returns a receipt, so starting checkout from Profile still returns to the catalogue. Normal cart Back/cancel retains the originating tab.
- Selection persists for the lifetime of this authenticated host (including ordinary Flutter orientation changes, tab changes and routes above it), not process termination or sign-out. The assignment's rotation behaviour is the target, not a disk-persisted last-tab setting. Device validation remains pending.

No Firebase remote writes, security-rule deployment, dependency changes, Git operations or APK build. Original Firebase project and Android identity retained.
