import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class RouteResult {
  const RouteResult({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;

  String get distanceText {
    if (distanceMeters < 1000) return '${distanceMeters.round()} m';
    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
  }

  String get durationText {
    final minutes = (durationSeconds / 60).round();
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    return '${hours}h${remaining.toString().padLeft(2, '0')}';
  }
}

class RoutingService {
  RoutingService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _baseUrl = 'https://valhalla1.openstreetmap.de';
  static const _userAgent = 'LUXORA/0.1 (contact@luxora.app)';

  Future<RouteResult?> getRoute({
    required LatLng origin,
    required LatLng destination,
    String costing = 'auto',
  }) async {
    try {
      final body = jsonEncode({
        'locations': [
          {'lat': origin.latitude, 'lon': origin.longitude},
          {'lat': destination.latitude, 'lon': destination.longitude},
        ],
        'costing': costing,
        'directions_options': {'units': 'kilometers'},
      });

      final response = await _client.post(
        Uri.parse('$_baseUrl/route'),
        headers: {
          'Content-Type': 'application/json',
          'User-Agent': _userAgent,
        },
        body: body,
      );

      if (response.statusCode != 200) return null;

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final trip = (data['trip'] as Map<String, dynamic>?) ?? {};
      final legs = (trip['legs'] as List?) ?? [];
      if (legs.isEmpty) return null;

      final leg = legs[0] as Map<String, dynamic>;
      final shape = leg['shape'] as String?;
      if (shape == null) return null;

      final points = _decodePolyline(shape, precision: 6);
      final summary = (trip['summary'] as Map<String, dynamic>?) ?? {};
      final distanceKm = (summary['length'] as num?)?.toDouble() ?? 0;
      final timeSec = (summary['time'] as num?)?.toDouble() ?? 0;

      return RouteResult(
        points: points,
        distanceMeters: distanceKm * 1000,
        durationSeconds: timeSec,
      );
    } catch (_) {
      return null;
    }
  }

  List<LatLng> _decodePolyline(String encoded, {int precision = 6}) {
    final points = <LatLng>[];
    var index = 0;
    var lat = 0;
    var lng = 0;
    var factor = 1.0;
    for (var i = 0; i < precision; i++) {
      factor *= 10;
    }

    while (index < encoded.length) {
      var shift = 0;
      var result = 0;
      int byte;

      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);
      lat += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

      shift = 0;
      result = 0;
      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);
      lng += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

      points.add(LatLng(lat / factor, lng / factor));
    }

    return points;
  }
}
