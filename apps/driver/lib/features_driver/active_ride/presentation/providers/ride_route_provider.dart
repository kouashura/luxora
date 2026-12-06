import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../../../core/services/routing_service.dart';

final routingServiceProvider = Provider<RoutingService>((ref) {
  return RoutingService();
});

class RouteKey {
  const RouteKey(this.from, this.to);
  final LatLng from;
  final LatLng to;

  @override
  bool operator ==(Object other) =>
      other is RouteKey &&
      other.from.latitude.toStringAsFixed(4) ==
          from.latitude.toStringAsFixed(4) &&
      other.from.longitude.toStringAsFixed(4) ==
          from.longitude.toStringAsFixed(4) &&
      other.to == to;

  @override
  int get hashCode => Object.hash(
        from.latitude.toStringAsFixed(4),
        from.longitude.toStringAsFixed(4),
        to.latitude,
        to.longitude,
      );
}

final rideRouteProvider =
    FutureProvider.autoDispose.family<RouteResult?, RouteKey>((ref, key) {
  return ref
      .watch(routingServiceProvider)
      .getRoute(origin: key.from, destination: key.to);
});


/// Retrouve les coordonnées d'une adresse (secours si Firestore n'a pas la destination).
final geocodeAddressProvider =
    FutureProvider.autoDispose.family<LatLng?, String>((ref, address) async {
  const token = String.fromEnvironment('MAPBOX_TOKEN');
  try {
    final url = 'https://api.mapbox.com/geocoding/v5/mapbox.places/'
        '${Uri.encodeComponent(address)}.json'
        '?limit=1&country=ci&proximity=-4.02,5.34&access_token=$token';
    final r = await http.get(Uri.parse(url));
    if (r.statusCode != 200) {
      debugPrint('GEOCODE ERREUR ${r.statusCode}');
      return null;
    }
    final feats = (jsonDecode(r.body)['features'] as List?) ?? [];
    if (feats.isEmpty) return null;
    final c = feats[0]['center'] as List;
    debugPrint('GEOCODE OK $address -> $c');
    return LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble());
  } catch (e) {
    debugPrint('GEOCODE EXCEPTION: $e');
    return null;
  }
});
