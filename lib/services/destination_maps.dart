import 'package:url_launcher/url_launcher.dart';
import '../models/delivery_location.dart';

/// Destination-only URL. No address text, order/customer ID, location source,
/// device origin, credentials or routing instructions cross this boundary.
Uri? destinationMapsUri(DeliveryCoordinate coordinate) {
  if (!coordinate.displayable) return null;
  return Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': '${coordinate.latitude},${coordinate.longitude}',
  });
}

Future<bool> openDestinationMaps(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);
