// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/delivery_location.dart';

/// Shared read-only presentation for a selected pin, independent of the map.
class LocationPinPreview extends StatelessWidget {
  const LocationPinPreview({super.key, required this.coordinate,
    this.isClassroom = false, this.selectedTitle});
  final DeliveryCoordinate? coordinate;
  final bool isClassroom;
  final String? selectedTitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pin = coordinate;
    return Semantics(liveRegion: true, child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.location_on_outlined, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, children: [
            Text(pin == null ? 'No pin selected' :
              (selectedTitle ?? (isClassroom ? 'Practice pin' : 'Selected pin')),
              style: theme.textTheme.titleSmall),
            if (pin != null) ...[
              const SizedBox(height: 4),
              Text('Latitude: ${pin.latitude.toStringAsFixed(6)}',
                key: const ValueKey('pin-latitude')),
              Text('Longitude: ${pin.longitude.toStringAsFixed(6)}',
                key: const ValueKey('pin-longitude')),
            ],
          ])),
      ]),
    ));
  }
}
