// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/map_provider.dart';
import '../services/device_location_platform.dart';
import '../widgets/order_session_guard.dart';
import '../widgets/delivery_map.dart';
import '../widgets/map_surface.dart';

/// Profile/settings preview route. This is deliberately not a delivery picker.
class MapPreviewScreen extends StatelessWidget {
  const MapPreviewScreen({super.key, this.config,
    this.surfaceBuilder = buildRasterMapSurface, this.session});

  final MapProviderConfig? config;
  final MapSurfaceBuilder surfaceBuilder;
  final LocationSession? session;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Map preview')),
    body: SafeArea(child: OrderSessionGuard(session: session,
      builder: (context, isActive) => DeliveryMap(
        config: config ?? MapProviderConfig.fromEnvironment(),
        surfaceBuilder: surfaceBuilder, destinationIsActive: isActive,
      ))),
  );
}
