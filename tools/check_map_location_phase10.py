"""Phase 10 offline specification checks, not actual Dart/Firestore execution.

The miniature pure-Python contract functions below are reference test oracles
for Phases 15/16. They never read Firebase, access a map/GPS, or deploy rules.
"""
from copy import deepcopy
import hashlib
import json
import math
from pathlib import Path
import re
import unittest
import xml.etree.ElementTree as ET

import yaml
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs" / "map_location"
CONTRACT = json.loads((DOC / "phase10_contract.json").read_text(encoding="utf-8"))
SCHEMA = CONTRACT["schema"]
FIELD = SCHEMA["optionalField"]
ABSENT = object()


def numeric(value):
    # Exact Python types; bool must never compare as a numeric coordinate.
    return type(value) in (int, float)


def finite_range(value, low, high, exclusive_low=False):
    if not numeric(value):
        return False
    # Check bounds before isfinite to avoid overflow on arbitrarily huge ints.
    return (low < value <= high if exclusive_low else low <= value <= high) and math.isfinite(value)


def deep_equal(a, b):
    """Exact logical data equality, no epsilon, no loose bool/string coercion."""
    if numeric(a) and numeric(b):
        return a == b and (type(a) is int or math.isfinite(a)) and (type(b) is int or math.isfinite(b))
    if type(a) is not type(b):
        return False
    if isinstance(a, dict):
        return a.keys() == b.keys() and all(deep_equal(a[k], b[k]) for k in a)
    if isinstance(a, list):
        return len(a) == len(b) and all(deep_equal(x, y) for x, y in zip(a, b))
    return a == b


def core_location_valid(pin, *, profile=False):
    if type(pin) is not dict:
        return False
    required = set(SCHEMA["coreRequired"]) | set(SCHEMA["profileExtraRequired"] if profile else SCHEMA["orderExtraRequired"])
    allowed = required | set(SCHEMA["coreOptional"])
    if not required <= pin.keys() <= allowed:
        return False
    if not finite_range(pin["latitude"], *SCHEMA["latitudeRange"]) or not finite_range(pin["longitude"], *SCHEMA["longitudeRange"]):
        return False
    if type(pin["source"]) is not str or pin["source"] not in SCHEMA["locationSources"]:
        return False
    if "accuracyMeters" in pin:
        if pin["source"] != SCHEMA["accuracySource"] or not finite_range(
            pin["accuracyMeters"], SCHEMA["accuracyExclusiveMin"], SCHEMA["accuracyInclusiveMax"], exclusive_low=True
        ):
            return False
    return True


def profile_pin_usable(profile):
    """Read-time validity; rejects stale binding and invalid optional location."""
    pin = profile.get(FIELD, ABSENT)
    if not core_location_valid(pin, profile=True):
        return False
    binding = pin["addressBinding"]
    if type(binding) is not dict or binding.keys() != set(SCHEMA["bindingKeys"]):
        return False
    limits = {"city": SCHEMA["maxCityLength"], "address": SCHEMA["maxAddressLength"]}
    for key, limit in limits.items():
        value = binding[key]
        if type(value) is not str or not value.strip() or len(value) > limit or value != value.strip():
            return False
        if type(profile.get(key)) is not str or profile[key] != value:
            return False
    return True


def profile_pin_transition_allowed(before, after):
    """Location-only transition policy; NOT complete Firestore authorization."""
    if FIELD not in after:
        return True  # absent on create, or explicit delete on update
    if before is not None and FIELD in before and deep_equal(before[FIELD], after[FIELD]):
        return True  # legacy merge can keep an existing stale/malformed field
    return profile_pin_usable(after)


def order_pin_write_allowed(delivery):
    return FIELD not in delivery or core_location_valid(delivery[FIELD])


def pin(**overrides):
    return {"latitude": 30.25, "longitude": 70.25, "source": "manualPin", **overrides}


def profile(**overrides):
    return {"name": "Synthetic User", "city": "Demo City", "address": "Example street 1", **overrides}


def bound_pin(**overrides):
    return pin(addressBinding={"city": "Demo City", "address": "Example street 1"}, **overrides)


class BaselineAndConfigurationTests(unittest.TestCase):
    def test_all_159_baseline_files_preserved_through_documented_changes(self):
        expected = json.loads((DOC / "phase10_baseline_sha256.json").read_text(encoding="utf-8"))
        self.assertEqual(len(expected), CONTRACT["baseline"]["files"])
        verify_preserved(self, expected)
        self.assertNotIn("MAP_LOCATION_PHASE10.md", expected)

    def test_version_application_identity_brand_and_tabs_retained(self):
        base = CONTRACT["baseline"]
        self.assertEqual(yaml.safe_load((ROOT / "pubspec.yaml").read_text())["version"], "3.1.0+4")
        self.assertEqual(base["version"], "3.0.0+3")
        self.assertIn('applicationId = "' + base["androidApplicationId"] + '"', (ROOT / "android/app/build.gradle.kts").read_text())
        info = json.loads((ROOT / "android/app/google-services.json").read_text())
        self.assertEqual(info["project_info"]["project_id"], base["firebaseProjectId"])
        for color in base["colors"]:
            self.assertIn("0xFF" + color[1:], (ROOT / "lib/theme/app_theme.dart").read_text())
        nav = (ROOT / "lib/screens/main_navigation_host.dart").read_text()
        for name in base["tabs"]:
            self.assertIn("'" + name + "'", nav)
        self.assertEqual(len(base["tabs"]), 3)

    def test_phase14_only_approved_map_gps_and_address_deps(self):
        deps = yaml.safe_load((ROOT / "pubspec.yaml").read_text())["dependencies"]
        self.assertEqual(deps["flutter_local_notifications"], "20.0.0")
        self.assertEqual(deps["cloud_firestore"], "^5.4.4")
        for package, version in CONTRACT["candidateDependencies"]["11"].items():
            self.assertEqual(deps[package], version)
        for package, version in CONTRACT["candidateDependencies"]["13"].items():
            self.assertEqual(deps[package], "14.0.2" if package == "geolocator" else version)
        for package, version in CONTRACT["candidateDependencies"]["14"].items():
            self.assertEqual(deps[package], version)

    def test_candidate_pins_are_exact_and_phase_separated(self):
        groups = CONTRACT["candidateDependencies"]
        self.assertEqual(set(groups), {"11", "13", "14"})
        self.assertEqual(set(groups["11"]), {"flutter_map", "latlong2"})
        self.assertEqual(set(groups["13"]), {"geolocator"})
        self.assertEqual(set(groups["14"]), {"geocoding"})
        for group in groups.values():
            for version in group.values():
                self.assertRegex(version, r"^\d+\.\d+\.\d+$")

    def test_only_planned_foreground_location_permissions(self):
        ns = "{http://schemas.android.com/apk/res/android}name"
        remove = "{http://schemas.android.com/tools}node"
        expected = set(CONTRACT["permissions"]["futureManifest"])
        actual = set()
        for manifest in (ROOT / "android/app/src").rglob("AndroidManifest.xml"):
            tree = ET.parse(manifest)
            declared = {tag.attrib.get(ns, "") for tag in tree.findall("uses-permission")
                        if tag.attrib.get(remove) != "remove"}
            locations = {name for name in declared if "LOCATION" in name}
            self.assertTrue(locations.issubset(expected), manifest)
            actual.update(locations)
        self.assertEqual(actual, expected)
        main = ET.parse(ROOT / "android/app/src/main/AndroidManifest.xml")
        self.assertEqual({e.attrib[ns] for e in main.findall("uses-permission")
                          if e.attrib.get(remove) != "remove"}, {
            "android.permission.INTERNET", "android.permission.POST_NOTIFICATIONS"
        } | expected)

    def test_default_provider_safe_and_demo_not_for_private_data(self):
        provider = CONTRACT["provider"]
        self.assertEqual(provider["defaultMode"], "disabled")
        self.assertEqual(provider["demoTileUrl"], "https://tile.openstreetmap.org/{z}/{x}/{y}.png")
        self.assertTrue(provider["demoOnlySyntheticLocations"] and provider["liveProviderRequiresApproval"])
        self.assertTrue(provider["httpsOnly"] and provider["attributionRequired"] and provider["respectHttpCacheHeaders"])
        self.assertIn("OpenStreetMap contributors", provider["demoAttribution"])
        self.assertGreaterEqual(provider["fallbackFreshnessDaysWhenHeadersUnreadable"], 7)
        self.assertFalse(provider["bulkDownload"] or provider["offlinePrefetch"] or provider["publicNominatim"])

    def test_foreground_permission_flow_design(self):
        permissions = CONTRACT["permissions"]
        self.assertEqual(set(permissions["futureManifest"]), {
            "android.permission.ACCESS_COARSE_LOCATION", "android.permission.ACCESS_FINE_LOCATION"
        })
        self.assertTrue(permissions["userGestureRequired"] and permissions["manualFallback"] and permissions["acceptApproximate"])
        self.assertFalse(permissions["background"] or permissions["foregroundService"] or permissions["automaticLocationOnResume"])
        for key in ("acquisitionTimeoutSeconds", "reverseLookupTimeoutSeconds", "maxSampleAgeSeconds"):
            self.assertGreater(permissions[key], 0)

    def test_reference_rules_and_emulator_config_unchanged(self):
        original = json.loads((DOC / "phase10_baseline_sha256.json").read_text())
        # Phase 15 implements the approved rules contract and expands emulator tests.
        verify_preserved(self, {path: original[path] for path in
            ("firestore.rules", "tools/rules_tests/rules.test.mjs")})
        for path in ("firebase.json", "firebase.emulator.json"):
            self.assertEqual(hashlib.sha256((ROOT / path).read_bytes()).hexdigest(), original[path])
        self.assertNotIn("firestore", json.loads((ROOT / "firebase.json").read_text()))
        cfg = json.loads((ROOT / "firebase.emulator.json").read_text())
        self.assertEqual(cfg["emulators"]["firestore"]["host"], "127.0.0.1")

    def test_docs_and_contract_explicitly_design_only(self):
        self.assertEqual(CONTRACT["implementationStatus"], "design-only")
        self.assertEqual(CONTRACT["phase"], 10)
        self.assertTrue((ROOT / "docs/phase10_intentional_changes.json").is_file())  # runtime fix provenance, not map phase
        for name in ("MASTER_PLAN_v1.0.md", "PHASE10_BASELINE_AUDIT.md", "PHASE10_PROVIDER_DEPENDENCIES.md",
                     "PHASE10_ARCHITECTURE_SECURITY.md", "PHASE10_TEST_REPORT.md"):
            self.assertTrue((DOC / name).is_file(), name)


class LocationSchemaReferenceTests(unittest.TestCase):
    def test_legacy_profile_and_order_without_pin_remain_valid(self):
        self.assertFalse(profile_pin_usable(profile()))
        self.assertTrue(profile_pin_transition_allowed(None, profile()))
        self.assertTrue(order_pin_write_allowed({"city": "Demo City", "address": "Example street 1"}))

    def test_manual_pin_and_device_pin_valid(self):
        self.assertTrue(core_location_valid(pin()))
        self.assertTrue(core_location_valid(pin(source="device", accuracyMeters=25.5)))
        self.assertTrue(core_location_valid(pin(source="device")))

    def test_coordinate_boundaries_inclusive(self):
        for a, b in [(-90, -180), (90, 180), (0, 0), (30, 70)]:
            with self.subTest(a=a, b=b):
                self.assertTrue(core_location_valid(pin(latitude=a, longitude=b)))

    def test_bounds_violation_and_non_finite_values_rejected(self):
        for field, values in [("latitude", [-90.01, 90.01]), ("longitude", [-180.01, 180.01])]:
            for value in values + [float("nan"), float("inf"), -float("inf"), 10**500]:
                with self.subTest(field=field, value=value):
                    self.assertFalse(core_location_valid(pin(**{field: value})))

    def test_wrong_coordinate_types_rejected(self):
        for field in ("latitude", "longitude"):
            for value in ["30.25", True, False, None, [], {}]:
                with self.subTest(field=field, value=value):
                    self.assertFalse(core_location_valid(pin(**{field: value})))

    def test_reject_extra_keys_and_missing_required_keys(self):
        self.assertFalse(core_location_valid(pin(uid="other-user")))
        self.assertFalse(core_location_valid(pin(rawGeocoder={"anything": 1})))
        for key in SCHEMA["coreRequired"]:
            p = pin()
            del p[key]
            self.assertFalse(core_location_valid(p))

    def test_optional_accuracy_only_device_and_finite_positive(self):
        self.assertFalse(core_location_valid(pin(accuracyMeters=25)))
        for value in [0, -1, 20100001, 1e100, float("nan"), float("inf"), True, None, "10"]:
            with self.subTest(value=value):
                self.assertFalse(core_location_valid(pin(source="device", accuracyMeters=value)))
        self.assertTrue(core_location_valid(pin(source="device", accuracyMeters=0.1)))
        self.assertTrue(core_location_valid(pin(source="device", accuracyMeters=20100000)))

    def test_invalid_source_rejected(self):
        for source in [None, True, "gps", "manual", "unknown", 0, []]:
            self.assertFalse(core_location_valid(pin(source=source)))

    def test_profile_binding_matches_current_address_exactly(self):
        current = profile(deliveryLocation=bound_pin())
        self.assertTrue(profile_pin_usable(current))
        self.assertTrue(profile_pin_transition_allowed(None, current))
        stale = deepcopy(current)
        stale["city"] = "Different city"
        self.assertFalse(profile_pin_usable(stale))
        self.assertTrue(profile_pin_transition_allowed(current, stale))
        self.assertFalse(profile_pin_transition_allowed(None, stale))

    def test_legacy_address_edit_remains_allowed_but_pin_hidden(self):
        old = profile(deliveryLocation=bound_pin())
        old_client = deepcopy(old)
        old_client["address"] = "New example address"
        self.assertTrue(profile_pin_transition_allowed(old, old_client))
        self.assertFalse(profile_pin_usable(old_client))
        # New client saving valid text without re-confirming removes the pin.
        del old_client["deliveryLocation"]
        self.assertTrue(profile_pin_transition_allowed(old, old_client))

    def test_missing_invalid_and_extra_profile_binding_rejected(self):
        for value in [pin(), pin(addressBinding=None), pin(addressBinding={"city": "Demo City"}),
                      pin(addressBinding={"city": "Demo City", "address": "Example street 1", "extra": 1})]:
            p = profile(deliveryLocation=value)
            self.assertFalse(profile_pin_usable(p))
            self.assertFalse(profile_pin_transition_allowed(profile(), p))

    def test_binding_nonempty_trimmed_and_length_bounded(self):
        for city, address in [("", "street"), ("   ", "street"), (" city ", "street"), ("X"*121, "street"),
                              ("city", "A"*501), ("city", "  "), ("city", None)]:
            current = profile(city=city, address=address, deliveryLocation=pin(addressBinding={"city": city, "address": address}))
            with self.subTest(city=city, address=address):
                self.assertFalse(profile_pin_usable(current))

    def test_changed_pin_cannot_be_saved_for_stale_binding(self):
        old = profile(deliveryLocation=bound_pin())
        updated = deepcopy(old)
        updated["address"] = "Other street"
        updated[FIELD]["latitude"] = 31
        self.assertFalse(profile_pin_transition_allowed(old, updated))
        updated[FIELD]["addressBinding"]["address"] = updated["address"]
        self.assertTrue(profile_pin_transition_allowed(old, updated))
        self.assertTrue(profile_pin_usable(updated))

    def test_remove_pin_and_avoid_null_on_new_writes(self):
        old = profile(deliveryLocation=bound_pin())
        self.assertTrue(profile_pin_transition_allowed(old, profile()))
        self.assertFalse(profile_pin_transition_allowed(old, profile(deliveryLocation=None)))
        self.assertFalse(profile_pin_transition_allowed(None, profile(deliveryLocation=None)))
        self.assertFalse(order_pin_write_allowed({FIELD: None}))

    def test_existing_malformed_optional_field_tolerated_without_reuse(self):
        old = profile(deliveryLocation={"latitude": "bad"})
        new = deepcopy(old)
        new["name"] = "Edited name"
        self.assertTrue(profile_pin_transition_allowed(old, new))
        self.assertFalse(profile_pin_usable(new))
        self.assertFalse(profile_pin_transition_allowed(None, new))
        self.assertTrue(profile_pin_transition_allowed(old, profile()))
        # A changed, malformed nested field must not be treated as unchanged;
        # Python's default True == 1 equality would incorrectly allow this.
        prior = profile(deliveryLocation={"latitude": 1})
        altered = profile(deliveryLocation={"latitude": True})
        self.assertFalse(profile_pin_transition_allowed(prior, altered))

    def test_order_core_has_no_profile_binding(self):
        self.assertTrue(order_pin_write_allowed({FIELD: pin()}))
        self.assertFalse(order_pin_write_allowed({FIELD: bound_pin()}))
        self.assertFalse(order_pin_write_allowed({FIELD: pin(latitude=100)}))

    def test_order_pin_absent_or_malformed_does_not_imply_coordinate(self):
        self.assertTrue(order_pin_write_allowed({}))
        for invalid in [None, [], "30,70", {"latitude": 0, "longitude": 0}]:
            self.assertFalse(order_pin_write_allowed({FIELD: invalid}))

    def test_receipt_nested_equal_regardless_of_key_order_and_numeric_representation(self):
        a = {"delivery": {FIELD: pin(latitude=30, longitude=70)}, "items": [{"quantity": 2}]}
        b = {"items": [{"quantity": 2}], "delivery": {FIELD: {"longitude": 70.0, "source": "manualPin", "latitude": 30.0}}}
        self.assertTrue(deep_equal(a, b))

    def test_receipt_changed_pin_or_missing_pin_not_equal(self):
        a = {"delivery": {FIELD: pin()}, "items": [{"quantity": 2}]}
        for replacement in [pin(latitude=30.25000001), pin(source="device"), pin(accuracyMeters=10), None]:
            b = deepcopy(a)
            b["delivery"][FIELD] = replacement
            self.assertFalse(deep_equal(a, b))
        b = deepcopy(a)
        del b["delivery"][FIELD]
        self.assertFalse(deep_equal(a, b))

    def test_receipt_list_order_extra_fields_and_boolean_are_distinct(self):
        self.assertFalse(deep_equal([{"id": "a"}, {"id": "b"}], [{"id": "b"}, {"id": "a"}]))
        self.assertFalse(deep_equal({"latitude": 1}, {"latitude": True}))
        self.assertFalse(deep_equal({"a": 1}, {"a": 1, "new": 2}))
        self.assertFalse(deep_equal({"a": float("nan")}, {"a": float("nan")}))
        self.assertTrue(deep_equal({"a": [1, None, "text", False]}, {"a": [1.0, None, "text", False]}))

    def test_safety_intents_explicit(self):
        for key in ("ownerOnly", "immutableOrders", "profileSaveExplicit", "checkoutDoesNotModifyProfile",
                    "receiptRequiresDeepEquality", "ignoreMismatchedOrMalformedSavedPin"):
            self.assertTrue(SCHEMA[key])
        self.assertFalse(SCHEMA["nullWritable"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
