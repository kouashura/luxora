import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';

class RouteMarker {
  const RouteMarker(this.position, {this.filled = false});
  final LatLng position;
  final bool filled;
}

class RideRouteMap extends StatefulWidget {
  const RideRouteMap({
    super.key,
    required this.route,
    required this.markers,
    this.driverPosition,
    this.followDriver = false,
    this.bottomPadding = 260,
    this.topPadding = 80,
    this.congestion = const [],
    this.showDriverMarker = false,
  });

  final List<LatLng> route;
  final List<RouteMarker> markers;
  final LatLng? driverPosition;
  final bool followDriver;
  final double bottomPadding;
  final double topPadding;
  final List<String> congestion;
  final bool showDriverMarker;

  @override
  State<RideRouteMap> createState() => _RideRouteMapState();
}

class _RideRouteMapState extends State<RideRouteMap> {
  MapboxMap? _map;
  PolylineAnnotationManager? _lines;
  CircleAnnotationManager? _circles;
  String _sig = '';
  late bool _follow = widget.followDriver;
  int _styleIdx = 1;
  bool _userMoved = false;
  CircleAnnotationManager? _driverMgr;
  CircleAnnotation? _driverAnn;
  Timer? _anim;
  LatLng? _shownDriver;
  double _bearing = 0;
  static const _geo = Distance();
  static const _styles = [
    'mapbox://styles/mapbox/light-v11',
    'mapbox://styles/mapbox/navigation-day-v1',
    'mapbox://styles/mapbox/satellite-streets-v12',
  ];
  static const _styleLabels = ['Plan', 'Trafic', 'Satellite'];

  String get _styleUri {
    if (_styleIdx == 1) {
      final n = DateTime.now();
      final t = n.hour * 60 + n.minute;
      if (t >= 1110 || t < 330) {
        return 'mapbox://styles/mapbox/navigation-night-v1';
      }
    }
    return _styles[_styleIdx];
  }

  int _congestionColor(String level) {
    switch (level) {
      case 'low':
        return 0xFF2ECC71;
      case 'moderate':
        return 0xFFF39C12;
      case 'heavy':
        return 0xFFE74C3C;
      case 'severe':
        return 0xFF8E0000;
      default:
        return LuxoraColors.champagne.value;
    }
  }

  Position _p(LatLng l) => Position(l.longitude, l.latitude);

  String _signature() {
    final r = widget.route;
    final route = r.isEmpty
        ? ''
        : '${r.length}${r.first.latitude.toStringAsFixed(4)}'
            '${r.last.latitude.toStringAsFixed(4)}';
    final m = widget.markers
        .map((e) => '${e.position.latitude.toStringAsFixed(5)}'
            '${e.position.longitude.toStringAsFixed(5)}${e.filled}')
        .join('|');
    return '$route#$m#${widget.congestion.length}';
  }

  Future<void> _onCreated(MapboxMap map) async {
    _map = map;
    _anim?.cancel();
    _driverAnn = null;
    _shownDriver = null;
    await map.compass.updateSettings(CompassSettings(enabled: false));
    await map.scaleBar.updateSettings(ScaleBarSettings(enabled: false));
    await map.gestures.updateSettings(
      GesturesSettings(rotateEnabled: false, pitchEnabled: false),
    );
    // Puck natif : suit le GPS en temps réel, avec pulsation dorée
    await map.location.updateSettings(LocationComponentSettings(
      enabled: true,
      pulsingEnabled: true,
      pulsingColor: LuxoraColors.champagne.value,
    ));
    _lines = await map.annotations.createPolylineAnnotationManager();
    _circles = await map.annotations.createCircleAnnotationManager();
    _driverMgr = await map.annotations.createCircleAnnotationManager();
    await _moveDriver(widget.driverPosition, animate: false);
    await _draw();
    await _applyCamera();
  }

  Future<void> _moveDriver(LatLng? target, {bool animate = true}) async {
    final mgr = _driverMgr;
    if (!widget.showDriverMarker || mgr == null || target == null) return;
    final from = _shownDriver;
    if (_driverAnn == null) {
      _driverAnn = await mgr.create(CircleAnnotationOptions(
        geometry: Point(coordinates: _p(target)),
        circleRadius: 11,
        circleColor: LuxoraColors.champagne.value,
        circleStrokeColor: LuxoraColors.obsidian.value,
        circleStrokeWidth: 4,
      ));
      _shownDriver = target;
      return;
    }
    _anim?.cancel();
    if (!animate || from == null) {
      final a = _driverAnn!;
      a.geometry = Point(coordinates: _p(target));
      await mgr.update(a);
      _shownDriver = target;
      return;
    }
    const steps = 16;
    var i = 0;
    _anim = Timer.periodic(const Duration(milliseconds: 60), (t) async {
      i++;
      final k = i / steps;
      final lat = from.latitude + (target.latitude - from.latitude) * k;
      final lng = from.longitude + (target.longitude - from.longitude) * k;
      final a = _driverAnn;
      if (a != null) {
        a.geometry = Point(coordinates: Position(lng, lat));
        await mgr.update(a);
      }
      _shownDriver = LatLng(lat, lng);
      if (i >= steps) t.cancel();
    });
  }

  @override
  void dispose() {
    _anim?.cancel();
    super.dispose();
  }

  Future<void> _draw() async {
    final lines = _lines, circles = _circles;
    if (lines == null || circles == null) return;
    _sig = _signature();
    debugPrint('DBG-ROUTE points=${widget.route.length} markers=${widget.markers.length} driver=${widget.driverPosition}');

    await lines.deleteAll();
    await circles.deleteAll();

    if (widget.route.length >= 2) {
      final coords = [for (final p in widget.route) _p(p)];
      await lines.create(PolylineAnnotationOptions(
        geometry: LineString(coordinates: coords),
        lineColor: LuxoraColors.obsidian.value,
        lineWidth: 9,
      ));
      final cg = widget.congestion;
      if (cg.isNotEmpty && cg.length == coords.length - 1) {
        var start = 0;
        for (var i = 1; i <= cg.length; i++) {
          if (i == cg.length || cg[i] != cg[start]) {
            await lines.create(PolylineAnnotationOptions(
              geometry: LineString(coordinates: coords.sublist(start, i + 1)),
              lineColor: _congestionColor(cg[start]),
              lineWidth: 5,
            ));
            start = i;
          }
        }
      } else {
        await lines.create(PolylineAnnotationOptions(
          geometry: LineString(coordinates: coords),
          lineColor: LuxoraColors.champagne.value,
          lineWidth: 5,
        ));
      }
    }

    for (final m in widget.markers) {
      await circles.create(CircleAnnotationOptions(
        geometry: Point(coordinates: _p(m.position)),
        circleRadius: 9,
        circleColor:
            (m.filled ? LuxoraColors.champagne : LuxoraColors.obsidian).value,
        circleStrokeColor:
            (m.filled ? LuxoraColors.obsidian : LuxoraColors.champagne).value,
        circleStrokeWidth: 3,
      ));
    }
  }

  Future<void> _applyCamera() async {
    if (_follow && widget.driverPosition != null) {
      await _followNow();
    } else {
      await _fitAll();
    }
  }

  Future<void> _followNow() async {
    final pos = widget.driverPosition;
    if (_map == null || pos == null) return;
    await _map!.easeTo(
      CameraOptions(center: Point(coordinates: _p(pos)), zoom: 16.5, pitch: 50, bearing: _bearing),
      MapAnimationOptions(duration: 800),
    );
  }

  Future<void> _fitAll() async {
    final map = _map;
    if (map == null) return;
    final pts = [
      ...widget.route,
      ...widget.markers.map((m) => m.position),
      if (widget.driverPosition != null) widget.driverPosition!,
    ];
    if (pts.isEmpty) return;
    final camera = await map.cameraForCoordinatesPadding(
      [for (final p in pts) Point(coordinates: _p(p))],
      CameraOptions(),
      MbxEdgeInsets(
        top: widget.topPadding,
        left: 50,
        bottom: widget.bottomPadding,
        right: 50,
      ),
      null,
      null,
    );
    await map.flyTo(camera, MapAnimationOptions(duration: 700));
  }

  @override
  void didUpdateWidget(covariant RideRouteMap old) {
    super.didUpdateWidget(old);

    if (old.driverPosition != widget.driverPosition) {
      final n = widget.driverPosition;
      final o = old.driverPosition;
      if (n != null && o != null && _geo(o, n) > 4) {
        _bearing = (_geo.bearing(o, n) + 360) % 360;
      }
      _moveDriver(n);
    }

    if (old.followDriver != widget.followDriver) {
      _follow = widget.followDriver;
      _userMoved = false;
      _applyCamera();
    }

    // Redessine seulement si le trajet a réellement changé
    if (_signature() != _sig) {
      _draw().then((_) {
        if (!_follow && !_userMoved) _fitAll();
      });
    }

    // Suivi du chauffeur
    if (_follow && old.driverPosition != widget.driverPosition) {
      _followNow();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerMove: (e) {
              if (e.delta.distance < 3) return;
              _userMoved = true;
              if (_follow) setState(() => _follow = false);
            },
            child: MapWidget(
            key: ValueKey('rideRouteMap$_styleIdx'),
            styleUri: _styleUri,
            cameraOptions: CameraOptions(
              center: Point(coordinates: Position(-4.0082563, 5.3599517)),
              zoom: 12,
            ),
            onMapCreated: _onCreated,
          ),
          ),
        ),
        if (widget.followDriver && !_follow)
          Positioned(
            top: 140,
            right: 16,
            child: SafeArea(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: LuxoraColors.champagne,
                  foregroundColor: LuxoraColors.obsidian,
                ),
                icon: const Icon(Icons.my_location_rounded, size: 18),
                label: const Text('Recentrer'),
                onPressed: () {
                  setState(() {
                    _follow = true;
                    _userMoved = false;
                  });
                  _applyCamera();
                },
              ),
            ),
          ),
        Positioned(
          top: 76,
          right: 16,
          child: SafeArea(
            child: Material(
              color: LuxoraColors.obsidian,
              shape: const CircleBorder(
                side: BorderSide(color: LuxoraColors.champagne),
              ),
              child: IconButton(
                icon: const Icon(Icons.layers_rounded,
                    color: LuxoraColors.champagne),
                tooltip: 'Style : ${_styleLabels[_styleIdx]}',
                onPressed: () => setState(
                    () => _styleIdx = (_styleIdx + 1) % _styles.length),
              ),
            ),
          ),
        ),
        Positioned(
          top: 16,
          right: 16,
          child: SafeArea(
            child: Material(
              color: LuxoraColors.obsidian,
              shape: const CircleBorder(
                side: BorderSide(color: LuxoraColors.champagne),
              ),
              child: IconButton(
                icon: Icon(
                  _follow
                      ? Icons.route_rounded
                      : Icons.my_location_rounded,
                  color: LuxoraColors.champagne,
                ),
                tooltip: _follow ? 'Voir le trajet' : 'Suivre ma position',
                onPressed: () {
                  setState(() {
                    _follow = !_follow;
                    _userMoved = false;
                  });
                  _applyCamera();
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
