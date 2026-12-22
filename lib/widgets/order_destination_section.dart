// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/order_history.dart';
import '../screens/order_destination_map_screen.dart';
import '../services/destination_maps.dart';
import '../services/device_location_platform.dart';
import '../services/map_provider.dart';
import 'location_pin_preview.dart';
import 'map_surface.dart';

/// Shows only the address/pin captured at purchase time. A new map route and
/// an external Maps launch each require a separate explicit customer action.
class OrderDestinationSection extends StatefulWidget {
  const OrderDestinationSection({super.key, required this.order,
    required this.config, required this.isActive, this.session,
    this.surfaceBuilder = buildRasterMapSurface,
    this.openMaps = openDestinationMaps});

  final SavedOrder order;
  final MapProviderConfig config;
  final bool Function() isActive;
  final LocationSession? session;
  final MapSurfaceBuilder surfaceBuilder;
  final Future<bool> Function(Uri) openMaps;

  @override
  State<OrderDestinationSection> createState() => _OrderDestinationSectionState();
}

class _OrderDestinationSectionState extends State<OrderDestinationSection> {
  bool _busy = false;
  bool get _active => mounted && widget.isActive();
  bool get _canViewMap => widget.config.available && !widget.config.isDemo;

  Future<void> _viewMap() async {
    if (!_active || _busy || !_canViewMap ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final delivery = widget.order.delivery;
    final config = widget.config;
    final session = widget.session;
    final surfaceBuilder = widget.surfaceBuilder;
    setState(() => _busy = true);
    try {
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => OrderDestinationMapScreen(delivery: delivery,
          config: config, session: session, surfaceBuilder: surfaceBuilder)));
    } finally {
      if (_active) setState(() => _busy = false);
    }
  }

  Future<void> _openMaps() async {
    if (!_active || _busy || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
    final order = widget.order;
    final pin = order.delivery.deliveryLocation?.coordinate;
    final uri = pin == null ? null : destinationMapsUri(pin);
    if (uri == null) return;
    setState(() => _busy = true);
    try {
      final confirmed = await showDialog<bool>(context: context, builder: (context) =>
        AlertDialog(
          scrollable: true,
          title: const Text('Open in Google Maps?'),
          content: const Text('Google Maps will receive the saved delivery coordinates. '
            'ShopEase does not send your name, phone, street address, order ID or '
            'current GPS location. Google Maps has its own privacy settings.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel')),
            FilledButton(key: const ValueKey('order-confirm-external-map'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Open Maps')),
          ],
        ));
      if (confirmed != true || !mounted || !_active || !identical(order, widget.order) ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      bool opened = false;
      try {
        opened = await widget.openMaps(uri);
      } catch (_) {
        // Never expose a destination URL, coordinate, or native exception.
      }
      if (!opened && mounted && _active && identical(order, widget.order) &&
          ModalRoute.of(context)?.isCurrent == true) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
          content: Text('Could not open Maps. Use the saved delivery address instead.')));
      }
    } finally {
      if (_active) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pin = widget.order.delivery.deliveryLocation?.coordinate;
    return Card(child: Padding(padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Delivery location', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        if (pin == null)
          Text(widget.order.hasUnusableDeliveryLocation
            ? 'The saved pin could not be read. Use the original delivery address above.'
            : 'No map pin was saved for this order. Use the original delivery address above.')
        else ...[
          LocationPinPreview(coordinate: pin, selectedTitle: 'Saved order pin'),
          const SizedBox(height: 8),
          const Text('This is the original destination from checkout. '
            'Profile changes do not update past orders.'),
          if (_canViewMap)
            OutlinedButton.icon(key: const ValueKey('order-view-map'),
              onPressed: _busy ? null : _viewMap,
              icon: const Icon(Icons.map_outlined), label: const Text('View delivery map'))
          else
            const Padding(padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Private map preview requires an approved map provider. '
                'The saved pin and text address are still available.')),
          TextButton.icon(key: const ValueKey('order-open-maps'),
            onPressed: _busy ? null : _openMaps,
            icon: const Icon(Icons.open_in_new), label: const Text('Open in Maps')),
        ],
      ]),
    ));
  }
}
