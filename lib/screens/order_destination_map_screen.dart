// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/order.dart';
import '../services/device_location_platform.dart';
import '../services/map_provider.dart';
import '../widgets/delivery_map.dart';
import '../widgets/location_pin_preview.dart';
import '../widgets/map_surface.dart';
import '../widgets/order_session_guard.dart';

/// Only the immutable order snapshot enters this screen. No GPS, profile
/// lookup, editing, geocoding or storage operations are available.
class OrderDestinationMapScreen extends StatelessWidget {
  const OrderDestinationMapScreen({super.key, required this.delivery,
    required this.config, this.session,
    this.surfaceBuilder = buildRasterMapSurface});

  final DeliveryDetails delivery;
  final MapProviderConfig config;
  final LocationSession? session;
  final MapSurfaceBuilder surfaceBuilder;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Delivery destination')),
    body: SafeArea(child: OrderSessionGuard(session: session,
      builder: (context, isActive) {
        final pin = delivery.deliveryLocation?.coordinate;
        final summary = Padding(padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min, children: [
              Text('Original delivery address',
                style: Theme.of(context).textTheme.titleMedium),
              Text('${delivery.address}, ${delivery.city}'),
              if (pin != null) ...[
                const SizedBox(height: 8),
                LocationPinPreview(coordinate: pin, selectedTitle: 'Saved order pin'),
              ],
            ]));
        final map = pin != null && config.available && !config.isDemo
          ? DeliveryMap(config: config, historicalDestination: pin,
              surfaceBuilder: surfaceBuilder, destinationIsActive: isActive)
          : const Center(child: Padding(padding: EdgeInsets.all(16),
              child: Text('A saved pin and an approved map provider are required. '
                'Use the original delivery address.',
                textAlign: TextAlign.center)));
        return LayoutBuilder(builder: (context, constraints) {
          // Compact landscape / large text: make the entire page scrollable.
          if (constraints.maxHeight < 480) {
            return ListView(children: [summary, SizedBox(height: 380, child: map)]);
          }
          return Column(children: [
            Flexible(child: SingleChildScrollView(child: summary)),
            Expanded(flex: 3, child: map),
          ]);
        });
      })),
  );
}
