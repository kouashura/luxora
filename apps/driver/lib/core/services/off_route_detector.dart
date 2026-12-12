import 'dart:math';

import 'package:latlong2/latlong.dart';

const _geo = Distance();

double _distToSegment(LatLng p, LatLng a, LatLng b) {
  const k = 111320.0;
  final c = cos(p.latitude * pi / 180);
  double x(double lng) => lng * k * c;
  double y(double lat) => lat * k;
  final px = x(p.longitude), py = y(p.latitude);
  final ax = x(a.longitude), ay = y(a.latitude);
  final bx = x(b.longitude), by = y(b.latitude);
  final dx = bx - ax, dy = by - ay;
  final len2 = dx * dx + dy * dy;
  final t = len2 == 0
      ? 0.0
      : (((px - ax) * dx + (py - ay) * dy) / len2).clamp(0.0, 1.0).toDouble();
  final cx = ax + t * dx, cy = ay + t * dy;
  return sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy));
}

double distanceToRoute(LatLng p, List<LatLng> route) {
  var best = double.infinity;
  for (var i = 0; i < route.length - 1; i++) {
    best = min(best, _distToSegment(p, route[i], route[i + 1]));
  }
  return best;
}

/// Détecte un chauffeur qui quitte l'itinéraire de référence ET s'éloigne
/// de la destination (évite les fausses alertes sur une rue parallèle).
class OffRouteDetector {
  OffRouteDetector({
    this.offRouteMeters = 100,
    this.strikes = 3,
    this.awayMeters = 120,
    this.cooldown = const Duration(seconds: 45),
  });

  final double offRouteMeters;
  final int strikes;
  final double awayMeters;
  final Duration cooldown;

  int _bad = 0;
  double? _minToDest;
  DateTime? _lastAlert;
  DateTime? _snoozeUntil;

  /// true => proposer « Recalculer l'itinéraire ».
  bool update({
    required LatLng position,
    required List<LatLng> route,
    required LatLng destination,
  }) {
    if (route.length < 2) return false;
    final toDest = _geo(position, destination);
    if (_minToDest == null || toDest < _minToDest!) _minToDest = toDest;
    _bad = distanceToRoute(position, route) > offRouteMeters ? _bad + 1 : 0;
    final now = DateTime.now();
    if (_snoozeUntil != null && now.isBefore(_snoozeUntil!)) return false;
    final movingAway = toDest > _minToDest! + awayMeters;
    if (_bad >= strikes &&
        movingAway &&
        (_lastAlert == null || now.difference(_lastAlert!) > cooldown)) {
      _lastAlert = now;
      _bad = 0;
      return true;
    }
    return false;
  }

  void snooze([Duration d = const Duration(minutes: 3)]) =>
      _snoozeUntil = DateTime.now().add(d);

  void reset() {
    _bad = 0;
    _minToDest = null;
    _lastAlert = null;
    _snoozeUntil = null;
  }
}
