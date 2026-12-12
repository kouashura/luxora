import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/services/routing_service.dart';
import 'ride_route_provider.dart';

String _fmtDist(double m) =>
    m < 1000 ? '${(m / 10).round() * 10} m' : '${(m / 1000).toStringAsFixed(1)} km';

String _fmtDur(double s) {
  final min = (s / 60).ceil();
  if (min < 60) return '$min min';
  return '${min ~/ 60}h${(min % 60).toString().padLeft(2, '0')}';
}

/// Icône de manœuvre à partir du type/modifier Mapbox.
IconData maneuverIcon(String type, String? modifier) {
  if (type == 'arrive') return Icons.flag_rounded;
  if (type == 'depart') return Icons.navigation_rounded;
  if (type == 'roundabout' || type == 'rotary' || type == 'roundabout turn') {
    return Icons.roundabout_right_rounded;
  }
  switch (modifier) {
    case 'left':
      return Icons.turn_left_rounded;
    case 'right':
      return Icons.turn_right_rounded;
    case 'slight left':
      return Icons.turn_slight_left_rounded;
    case 'slight right':
      return Icons.turn_slight_right_rounded;
    case 'sharp left':
      return Icons.turn_sharp_left_rounded;
    case 'sharp right':
      return Icons.turn_sharp_right_rounded;
    case 'uturn':
      return Icons.u_turn_left_rounded;
    default:
      return Icons.straight_rounded;
  }
}

@immutable
class NavState {
  const NavState({
    this.route,
    this.remainingMeters = 0,
    this.remainingSeconds = 0,
    this.nextStep,
    this.nextStepMeters = 0,
    this.bearing,
    this.rerouting = false,
    this.failed = false,
    this.arrived = false,
    this.snapped,
    this.snapIndex = 0,
  });

  final RouteResult? route;
  final double remainingMeters;
  final double remainingSeconds;
  final RouteStep? nextStep;
  final double nextStepMeters;
  final double? bearing;
  final bool rerouting;
  final bool failed;
  final bool arrived;

  /// Position du chauffeur ramenée sur le tracé (null si hors route).
  final LatLng? snapped;
  final int snapIndex;

  /// Vrai seulement tant qu'AUCUN tracé n'a été calculé.
  bool get loading => route == null && !failed;
  String get distanceText => _fmtDist(remainingMeters);
  String get durationText => _fmtDur(remainingSeconds);
  String get nextStepText => _fmtDist(nextStepMeters);
}

class _Snap {
  _Snap(this.index, this.t, this.dist);
  final int index;
  final double t;
  final double dist;
}

class NavigationNotifier extends StateNotifier<NavState> {
  NavigationNotifier(this._svc, this._dest) : super(const NavState());

  final RoutingService _svc;
  final LatLng _dest;
  static const _d = Distance();
  static const offRouteMeters = 40.0;

  List<double> _cum = const [];
  List<double> _stepCum = const [];
  int _last = 0;
  int _offCount = 0;
  bool _fetching = false;
  DateTime _lastFetch = DateTime.fromMillisecondsSinceEpoch(0);

  /// À appeler à chaque nouvelle position GPS du chauffeur.
  Future<void> update(LatLng pos) async {
    final r = state.route;
    if (r == null) {
      if (DateTime.now().difference(_lastFetch).inSeconds >= 5) {
        await _fetch(pos);
      }
      return;
    }
    final n = r.points.length;
    var s = _snap(r.points, pos, math.max(0, _last - 5), math.min(n - 2, _last + 100));
    if (s.dist > 60) s = _snap(r.points, pos, 0, n - 2);

    if (s.dist > offRouteMeters) {
      _offCount++;
      if (_offCount >= 2 &&
          !_fetching &&
          DateTime.now().difference(_lastFetch).inSeconds >= 8) {
        _fetch(pos, reroute: true);
      }
    } else {
      _offCount = 0;
      _last = s.index;
    }

    final seg = _cum[s.index + 1] - _cum[s.index];
    final cur = _cum[s.index] + s.t * seg;
    final total = _cum.last;
    final remaining = math.max(0.0, total - cur);
    final seconds = total > 0 ? r.durationSeconds * remaining / total : 0.0;

    RouteStep? next;
    var nextM = 0.0;
    for (var i = 0; i < r.steps.length; i++) {
      if (_stepCum[i] > cur + 8) {
        next = r.steps[i];
        nextM = _stepCum[i] - cur;
        break;
      }
    }

    if (!mounted) return;
    state = NavState(
      route: r,
      remainingMeters: remaining,
      remainingSeconds: seconds,
      nextStep: next,
      nextStepMeters: nextM,
      bearing: (_d.bearing(r.points[s.index], r.points[s.index + 1]) + 360) % 360,
      rerouting: state.rerouting,
      arrived: remaining < 30,
      snapped: s.dist <= offRouteMeters
          ? _lerp(r.points[s.index], r.points[s.index + 1], s.t)
          : null,
      snapIndex: s.index,
    );
  }

  LatLng _lerp(LatLng a, LatLng b, double t) => LatLng(
        a.latitude + (b.latitude - a.latitude) * t,
        a.longitude + (b.longitude - a.longitude) * t,
      );

  Future<void> _fetch(LatLng pos, {bool reroute = false}) async {
    if (_fetching) return;
    _fetching = true;
    _lastFetch = DateTime.now();
    if (reroute && mounted) {
      state = NavState(
        route: state.route,
        remainingMeters: state.remainingMeters,
        remainingSeconds: state.remainingSeconds,
        nextStep: state.nextStep,
        nextStepMeters: state.nextStepMeters,
        bearing: state.bearing,
        rerouting: true,
      );
    }
    final r = await _svc.getRoute(origin: pos, destination: _dest);
    _fetching = false;
    if (!mounted) return;
    if (r == null || r.points.length < 2) {
      state = NavState(
        route: state.route,
        remainingMeters: state.remainingMeters,
        remainingSeconds: state.remainingSeconds,
        nextStep: state.nextStep,
        nextStepMeters: state.nextStepMeters,
        bearing: state.bearing,
        failed: state.route == null,
      );
      return;
    }
    _prepare(r);
    _last = 0;
    _offCount = 0;
    state = NavState(
      route: r,
      remainingMeters: r.distanceMeters,
      remainingSeconds: r.durationSeconds,
    );
    await update(pos);
  }

  void _prepare(RouteResult r) {
    final p = r.points;
    _cum = List<double>.filled(p.length, 0);
    for (var i = 1; i < p.length; i++) {
      _cum[i] = _cum[i - 1] + _d(p[i - 1], p[i]);
    }
    _stepCum = [
      for (final st in r.steps) _cumAt(_snap(p, st.location, 0, p.length - 2)),
    ];
  }

  double _cumAt(_Snap s) =>
      _cum[s.index] + s.t * (_cum[s.index + 1] - _cum[s.index]);

  /// Projette [p] sur le tracé (approximation plane, précise à l'échelle d'une ville).
  _Snap _snap(List<LatLng> pts, LatLng p, int from, int to) {
    final kx = math.cos(p.latitudeInRad) * 111320.0;
    const ky = 110540.0;
    var best = _Snap(from, 0, double.infinity);
    for (var i = from; i <= to && i + 1 < pts.length; i++) {
      final a = pts[i], b = pts[i + 1];
      final ax = (a.longitude - p.longitude) * kx;
      final ay = (a.latitude - p.latitude) * ky;
      final bx = (b.longitude - p.longitude) * kx;
      final by = (b.latitude - p.latitude) * ky;
      final dx = bx - ax, dy = by - ay;
      final len2 = dx * dx + dy * dy;
      final t = len2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0);
      final px = ax + t * dx, py = ay + t * dy;
      final dist = math.sqrt(px * px + py * py);
      if (dist < best.dist) best = _Snap(i, t, dist);
    }
    return best;
  }
}

/// Un état par destination. Le tracé reste affiché pendant un recalcul.
final navigationProvider = StateNotifierProvider.autoDispose
    .family<NavigationNotifier, NavState, LatLng>((ref, dest) {
  return NavigationNotifier(ref.watch(routingServiceProvider), dest);
});
