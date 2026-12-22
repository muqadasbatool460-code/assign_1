"""Offline source/provenance checks; not Dart or Flutter execution."""
import hashlib
import json
import unittest
from pathlib import Path
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]
def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

class Phase12SourceChecks(unittest.TestCase):
    def test_phase11_input_and_three_intentional_changes(self):
        manifest = json.loads(read('docs/map_location/phase12_input_sha256.json'))
        changes = json.loads(read('docs/phase12_intentional_changes.json'))
        self.assertEqual(len(manifest), 181)
        self.assertEqual(set(changes), {'lib/widgets/delivery_map.dart',
            'lib/widgets/map_surface.dart', 'lib/widgets/settings_section.dart'})
        for name, change in changes.items():
            self.assertEqual(change['before'], manifest[name])
            self.assertNotEqual(change['before'], change['after'])
        verify_preserved(self, manifest)

    def test_coordinate_validation_and_precision_contract(self):
        src = read('lib/models/delivery_location.dart')
        for token in ('latitude is! num', 'longitude is! num', '!lat.isFinite',
            '!lng.isFinite', 'lat.abs() > 90', 'lng.abs() > 180', '85.05112878',
            'DeliveryCoordinate._(lat, lng)', 'value.length != 3',
            "source = 'manualPin'", "'latitude': coordinate.latitude",
            "'longitude': coordinate.longitude"):
            self.assertIn(token, src)
        for token in ('clamp(', 'toStringAsFixed(', '% 360'):
            self.assertNotIn(token, src)
        self.assertEqual(json.loads(read('docs/map_location/phase10_contract.json'))
            ['schema']['coreRequired'], ['latitude','longitude','source'])

    def test_transaction_requires_ready_explicit_confirm_once(self):
        draft = read('lib/services/manual_pin_selection.dart')
        for token in ('bool _mapReady = false', 'bool _finished = false',
            'config.available && _mapReady && !_finished', 'canSelect && _candidate != null',
            'if (!canSelect || !coordinate.displayable) return false',
            '_candidate = coordinate', 'if (!canConfirm || candidate == null) return null',
            '_finished = true', 'void cancel()', '_candidate = null'):
            self.assertIn(token, draft)

    def test_classroom_isolation_and_existing_selection_scope(self):
        draft = read('lib/services/manual_pin_selection.dart')
        self.assertIn('initial.scope == scope', draft)
        self.assertIn('isClassroom ? null : _location', draft)
        picker = read('lib/screens/manual_location_picker_screen.dart')
        self.assertIn('if (!config.available || config.isDemo) return null', picker)
        self.assertIn('return result?.deliveryLocation;', picker)
        self.assertIn('result.isClassroom == _config.isDemo',
            read('lib/screens/location_picker_preview_screen.dart'))

    def test_map_tap_and_marker_adapter(self):
        src = read('lib/widgets/map_surface.dart')
        for token in ('onTap: widget.spec.onPinTap == null ? null',
            'DeliveryCoordinate.tryCreate(point.latitude, point.longitude)',
            'selected.displayable', 'widget.spec.onPinTap?.call(selected)',
            'MarkerLayer(markers:', 'alignment: Alignment.center',
            'map-selected-marker', 'label: \'Selected map pin\''):
            self.assertIn(token, src)

    def test_center_control_and_generation_readiness(self):
        src = read('lib/widgets/delivery_map.dart')
        for token in ('_selectionReady', '_loaded && !_failed && !_timedOut',
            'if (!_current(generation) || !_selectionReady || !pin.displayable) return;',
            'widget.onSelectionAvailabilityChanged?.call(ready)',
            'map-use-center', '_selectCenter', 'DeliveryCoordinate.tryCreate(_viewport.latitude',
            'widget.onPinSelected == null ? null : widget.selectedPin',
            'Icons.add,', 'onPinTap: _historical || widget.onPinSelected == null ? null'):
            self.assertIn(token, src)
        camera = src.split('void _cameraChanged', 1)[1].split('void _tileResult', 1)[0]
        self.assertNotIn('_select(', camera)

    def test_picker_cancel_confirm_clear_and_scrolling(self):
        src = read('lib/screens/manual_location_picker_screen.dart')
        for token in ('_draft = ManualPinDraft(config: widget.config, initial: widget.initial,',
            '_draft = ManualPinDraft(config: b, now: _now)', 'Navigator.of(context).pop<ManualPinSelection>(result)',
            'Navigator.of(context).pop<ManualPinSelection>()', 'if (_closing) return;',
            '_draft.cancel()', 'picker-clear', 'picker-cancel', 'picker-confirm',
            '_draft.canConfirm && _active && !_reviewing && _reviewComplete ? _confirm : null', 'ConstrainedBox',
            'SingleChildScrollView(child: _panel(context))'):
            self.assertIn(token, src)

    def test_preview_and_settings_entry_nonpersistent(self):
        preview = read('lib/widgets/location_pin_preview.dart')
        host = read('lib/screens/location_picker_preview_screen.dart')
        self.assertIn('Semantics(liveRegion: true', preview)
        self.assertIn('toStringAsFixed(6)', preview)
        self.assertIn('No pin selected', preview)
        self.assertIn('if (result != null', host)
        self.assertIn('if (!mounted || !_active) return', host)
        self.assertIn('Clear confirmed preview', host)
        self.assertIn('No delivery data is saved', host)
        settings = read('lib/widgets/settings_section.dart')
        self.assertIn('settings-location-picker', settings)
        self.assertIn('LocationPickerPreviewScreen(liveAssistance: true, session: session)', settings)
        self.assertIn('MapPreviewScreen(session: session)', settings)

    def test_only_documented_later_dependency_permission_changes_no_persistence(self):
        old = json.loads(read('docs/map_location/phase12_input_sha256.json'))
        # Phase 13 explicitly owns the dependency and manifest changes.
        verify_preserved(self, {name: old[name] for name in
            ('pubspec.yaml', 'android/app/src/main/AndroidManifest.xml')})
        # Profile persistence/rules are approved Phase 15 changes only.
        verify_preserved(self, {name: old[name] for name in
            ('firestore.rules','lib/screens/profile_screen.dart','lib/screens/checkout_screen.dart')})
        for name in ('pubspec.lock','lib/theme/app_theme.dart',
            'lib/services/order_service.dart'):
            verify_preserved(self, {name: old[name]})
        for name in ('lib/models/delivery_location.dart','lib/services/manual_pin_selection.dart',
            'lib/screens/manual_location_picker_screen.dart','lib/screens/location_picker_preview_screen.dart',
            'lib/widgets/location_pin_preview.dart'):
            for forbidden in ('cloud_firestore','package:firebase_auth','SharedPreferences','package:geolocator/',
                'package:geocoding/', 'Geolocator.', 'getCurrentPosition', 'requestPermission('):
                self.assertNotIn(forbidden,read(name),name)

    def test_flutter_test_sources_and_documentation(self):
        for name in ('test/manual_pin_selection_test.dart','test/manual_location_picker_test.dart',
            'test/raster_map_pin_test.dart','MAP_LOCATION_PHASE12.md',
            'docs/map_location/PHASE12_IMPLEMENTATION.md','docs/map_location/PHASE12_TEST_REPORT.md'):
            self.assertTrue((ROOT/name).is_file(), name)
        self.assertIn('old.onPinTap!', read('test/manual_location_picker_test.dart'))
        self.assertIn('MemoryTiles()', read('test/raster_map_pin_test.dart'))
        self.assertIn('tester.drag(map', read('test/raster_map_pin_test.dart'))

if __name__ == '__main__':
    unittest.main(verbosity=2)
