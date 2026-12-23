import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class RouteResult {
  const RouteResult({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    this.congestion = const [],
    this.estimated = false,
    this.typicalSeconds,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
  final List<String> congestion;

  /// Vrai si Mapbox n'a pas répondu : tracé direct entre les points (secours).
  final bool estimated;

  /// Durée habituelle à cette heure (Mapbox), pour mesurer le retard dû aux bouchons.
  final double? typicalSeconds;

  /// Minutes perdues dans les bouchons par rapport à d'habitude (0 si inconnu).
  int get trafficDelayMinutes {
    final t = typicalSeconds;
    if (t == null || t <= 0) return 0;
    final d = ((durationSeconds - t) / 60).round();
    return d > 0 ? d : 0;
  }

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

/// Itinéraires Mapbox, toujours dans l'ordre donné (départ → arrêts → arrivée).
/// 1) driving-traffic, 2) driving si le trafic ne répond pas, avec délai maximal
/// et un second essai. Les résultats récents sont gardés 2 minutes en mémoire.
class RoutingService {
  RoutingService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _token = String.fromEnvironment('MAPBOX_TOKEN');
  static const _timeout = Duration(seconds: 12);
  static final Map<String, (DateTime, RouteResult)> _cache = {};

  Future<RouteResult?> getRoute({
    required LatLng origin,
    required LatLng destination,
    String costing = 'auto',
    List<LatLng> via = const [],
  }) async {
    final pts = <LatLng>[origin];
    for (final p in [...via, destination]) {
      // Ignore un point collé au précédent (évite les demi-tours parasites).
      if (const Distance()(pts.last, p) > 15) pts.add(p);
    }
    if (pts.length < 2) pts.add(destination);
    if (pts.length > 25) return null;
    final coords = pts
        .map((p) => '${p.longitude.toStringAsFixed(6)},${p.latitude.toStringAsFixed(6)}')
        .join(';');
    final hit = _cache[coords];
    if (hit != null && DateTime.now().difference(hit.$1).inMinutes < 2) {
      return hit.$2;
    }
    for (final profile in ['driving-traffic', 'driving-traffic', 'driving']) {
      final r = await _fetch(profile, coords, pts.length - 1);
      if (r != null) {
        if (_cache.length > 30) _cache.clear();
        _cache[coords] = (DateTime.now(), r);
        return r;
      }
    }
    debugPrint('ROUTING: échec Mapbox, aucun tracé');
    return null;
  }

  Future<RouteResult?> _fetch(String profile, String coords, int legs) async {
    try {
      final url = 'https://api.mapbox.com/directions/v5/mapbox/$profile/$coords'
          '?geometries=polyline6&overview=full'
          '${legs == 1 ? '&alternatives=true' : ''}'
          '${profile == 'driving-traffic' ? '&annotations=congestion' : ''}'
          '&access_token=$_token';
      final response = await _client.get(Uri.parse(url)).timeout(_timeout);
      if (response.statusCode != 200) {
        debugPrint('ROUTING $profile ERREUR ${response.statusCode}');
        return null;
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final routes = (data['routes'] as List?) ?? [];
      if (routes.isEmpty) return null;
      // Le plus rapide parmi les itinéraires proposés (trafic compris).
      var r = routes[0] as Map<String, dynamic>;
      for (final x in routes.skip(1)) {
        final m = x as Map<String, dynamic>;
        if ((m['duration'] as num) < (r['duration'] as num)) r = m;
      }
      final points = _decodePolyline(r['geometry'] as String, precision: 6);
      if (points.length < 2) return null;
      List<String> cong = const [];
      try {
        final legList = r['legs'] as List;
        if (legList.length == legs) {
          final all = <String>[];
          for (final leg in legList) {
            final ann = (leg as Map)['annotation'] as Map?;
            all.addAll(((ann?['congestion'] as List?) ?? []).cast<String>());
          }
          // Couleurs du trafic seulement si elles collent exactement au tracé.
          if (all.length == points.length - 1) cong = all;
        }
      } catch (_) {}
      return RouteResult(
        congestion: cong,
        points: points,
        distanceMeters: (r['distance'] as num).toDouble(),
        durationSeconds: (r['duration'] as num).toDouble(),
        typicalSeconds: (r['duration_typical'] as num?)?.toDouble(),
      );
    } catch (e) {
      debugPrint('ROUTING $profile EXCEPTION: $e');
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
