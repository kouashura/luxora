import 'dart:async';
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
    this.offRoute = false,
    this.nearEnd = false,
    this.straightMeters = 0,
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

  /// Le chauffeur s'est écarté du tracé (confirmé sur 2 positions).
  final bool offRoute;

  /// À moins de 100 m de la destination (distance directe).
  final bool nearEnd;
  final double straightMeters;

  /// Vrai seulement tant qu'AUCUN tracé n'a été calculé.
  bool get loading => route == null && !failed;
  String get distanceText => _fmtDist(remainingMeters);
  String get durationText => _fmtDur(remainingSeconds);
  String get nextStepText => _fmtDist(nextStepMeters);
  String get straightText => _fmtDist(straightMeters);

  NavState copyWith({bool? rerouting, bool? failed}) => NavState(
        route: route,
        remainingMeters: remainingMeters,
        remainingSeconds: remainingSeconds,
        nextStep: nextStep,
        nextStepMeters: nextStepMeters,
        bearing: bearing,
        rerouting: rerouting ?? this.rerouting,
        failed: failed ?? this.failed,
        arrived: arrived,
        snapped: snapped,
        snapIndex: snapIndex,
        offRoute: offRoute,
        nearEnd: nearEnd,
        straightMeters: straightMeters,
      );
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
  static const nearEndMeters = 100.0;

  List<double> _cum = const [];
  List<double> _stepCum = const [];
  int _last = 0;
  int _offCount = 0;
  bool _fetching = false;
  DateTime _lastFetch = DateTime.fromMillisecondsSinceEpoch(0);
  LatLng? _prev;
  double? _heading;

  /// À appeler à chaque nouvelle position GPS du chauffeur. Ne lève jamais.
  Future<void> update(LatLng pos) async {
    try {
      await _update(pos);
    } catch (e) {
      debugPrint('NAV update: $e');
    }
  }

  Future<void> _update(LatLng pos) async {
    final pp = _prev;
    if (pp == null) {
      _prev = pos;
    } else if (_d(pp, pos) > 6) {
      _heading = (_d.bearing(pp, pos) + 360) % 360;
      _prev = pos;
    }

    final r = state.route;
    if (r == null) {
      if (!_fetching && DateTime.now().difference(_lastFetch).inSeconds >= 5) {
        await _fetch(pos);
      }
      return;
    }
    final n = r.points.length;
    if (n < 2 || _cum.length != n || _stepCum.length != r.steps.length) return;

    var s = _snap(r.points, pos, math.max(0, _last - 5), math.min(n - 2, _last + 100));
    if (s.dist > 60 || s.dist.isInfinite) s = _snap(r.points, pos, 0, n - 2);
    if (s.dist.isInfinite || s.index < 0 || s.index > n - 2) return;

    final off = s.dist > offRouteMeters;
    if (off) {
      _offCount++;
      if (_offCount >= 2 &&
          !_fetching &&
          DateTime.now().difference(_lastFetch).inSeconds >= 8) {
        unawaited(_fetch(pos, reroute: true));
      }
    } else {
      _offCount = 0;
      _last = s.index;
    }
    final showOff = _offCount >= 2;

    final seg = _cum[s.index + 1] - _cum[s.index];
    final cur = _cum[s.index] + s.t * seg;
    final total = _cum.last;
    final remaining = math.max(0.0, total - cur) + (off ? s.dist : 0.0);
    final seconds = total > 0 ? r.durationSeconds * remaining / total : 0.0;

    RouteStep? next;
    var nextM = 0.0;
    if (!showOff) {
      for (var i = 0; i < r.steps.length; i++) {
        if (_stepCum[i] > cur + 8) {
          next = r.steps[i];
          nextM = _stepCum[i] - cur;
          break;
        }
      }
    }

    final straight = _d(pos, _dest);
    final segBearing =
        (_d.bearing(r.points[s.index], r.points[s.index + 1]) + 360) % 360;

    if (!mounted) return;
    state = NavState(
      route: r,
      remainingMeters: remaining,
      remainingSeconds: seconds,
      nextStep: next,
      nextStepMeters: nextM,
      bearing: showOff && _heading != null ? _heading : segBearing,
      rerouting: state.rerouting,
      arrived: straight < 25 || (!showOff && remaining < 30),
      snapped: showOff
          ? null
          : _lerp(r.points[s.index], r.points[s.index + 1], s.t),
      snapIndex: s.index,
      offRoute: showOff,
      nearEnd: straight <= nearEndMeters,
      straightMeters: straight,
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
    var ok = false;
    try {
      if (reroute && mounted) state = state.copyWith(rerouting: true);
      final r = await _svc.getRoute(
        origin: pos,
        destination: _dest,
        heading: reroute ? _heading : null,
      );
      if (!mounted) return;
      if (r == null || r.points.length < 2) {
        state = state.copyWith(rerouting: false, failed: state.route == null);
      } else {
        _prepare(r);
        _last = 0;
        _offCount = 0;
        state = NavState(
          route: r,
          remainingMeters: r.distanceMeters,
          remainingSeconds: r.durationSeconds,
        );
        ok = true;
      }
    } catch (e) {
      debugPrint('NAV fetch: $e');
      if (mounted) {
        state = state.copyWith(rerouting: false, failed: state.route == null);
      }
    } finally {
      _fetching = false;
    }
    if (ok && mounted) await update(pos);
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
