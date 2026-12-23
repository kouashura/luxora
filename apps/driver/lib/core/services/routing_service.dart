import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class RouteStep {
  const RouteStep({
    required this.instruction,
    required this.distanceMeters,
    required this.location,
    required this.type,
    this.modifier,
  });

  final String instruction;
  final double distanceMeters;
  final LatLng location;
  final String type;
  final String? modifier;
}

class RouteResult {
  const RouteResult({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    this.congestion = const [],
    this.steps = const [],
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
  final List<String> congestion;
  final List<RouteStep> steps;

  String get etaText {
    final t = DateTime.now().add(Duration(seconds: durationSeconds.round()));
    return '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
  }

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

  static const _token = String.fromEnvironment('MAPBOX_TOKEN');

  Future<RouteResult?> getRoute({
    required LatLng origin,
    required LatLng destination,
    String costing = 'auto',
    double? heading,
  }) async {
    if (heading != null) {
      final r = await _getRoute(origin, destination, heading);
      if (r != null) return r;
    }
    return _getRoute(origin, destination, null);
  }

  Future<RouteResult?> _getRoute(
      LatLng origin, LatLng destination, double? heading) async {
    try {
      final bearing =
          heading == null ? '' : '&bearings=${heading.round()},60;';
      final url = 'https://api.mapbox.com/directions/v5/mapbox/driving-traffic/'
          '${origin.longitude},${origin.latitude};'
          '${destination.longitude},${destination.latitude}'
          '?geometries=polyline6&overview=full&annotations=congestion&alternatives=true&steps=true&language=fr$bearing&access_token=$_token';
      final response = await _client.get(Uri.parse(url));
      if (response.statusCode != 200) {
        debugPrint('ROUTING ERREUR ${response.statusCode}: ${response.body}');
        return null;
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final routes = (data['routes'] as List?) ?? [];
      if (routes.isEmpty) {
        debugPrint('ROUTING: aucune route (${data['code']})');
        return null;
      }
      // Le plus rapide parmi les itinéraires proposés (trafic compris).
      var r = routes[0] as Map<String, dynamic>;
      for (final x in routes.skip(1)) {
        final m = x as Map<String, dynamic>;
        if ((m['duration'] as num) < (r['duration'] as num)) r = m;
      }
      final points = _decodePolyline(r['geometry'] as String, precision: 6);
      debugPrint('ROUTING OK points=${points.length}');
      List<String> cong = const [];
      try {
        final legs = r['legs'] as List;
        final ann = (legs[0] as Map)['annotation'] as Map?;
        cong = ((ann?['congestion'] as List?) ?? []).cast<String>();
      } catch (_) {}
      List<RouteStep> steps = const [];
      try {
        final legs = r['legs'] as List;
        final raw = ((legs[0] as Map)['steps'] as List?) ?? [];
        steps = raw.map((e) {
          final m = e as Map;
          final man = m['maneuver'] as Map;
          final loc = man['location'] as List;
          return RouteStep(
            instruction: (man['instruction'] ?? '') as String,
            distanceMeters: (m['distance'] as num).toDouble(),
            location: LatLng((loc[1] as num).toDouble(), (loc[0] as num).toDouble()),
            type: (man['type'] ?? '') as String,
            modifier: man['modifier'] as String?,
          );
        }).toList();
      } catch (_) {}
      return RouteResult(
        steps: steps,
        congestion: cong,
        points: points,
        distanceMeters: (r['distance'] as num).toDouble(),
        durationSeconds: (r['duration'] as num).toDouble(),
      );
    } catch (e) {
      debugPrint('ROUTING EXCEPTION: $e');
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
