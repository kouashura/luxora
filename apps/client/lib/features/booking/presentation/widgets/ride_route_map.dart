import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import '../../../../design_system/foundations/colors/luxora_colors.dart';

class RouteMarker {
  const RouteMarker(this.position, {this.filled = false});
  final ll.LatLng position;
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
    this.heading,
    this.progressIndex = 0,
    this.progressPoint,
    this.onRefresh,
  });

  final List<ll.LatLng> route;
  final List<RouteMarker> markers;
  final ll.LatLng? driverPosition;
  final bool followDriver;
  final double bottomPadding;
  final double topPadding;
  final List<String> congestion;
  final bool showDriverMarker;

  /// Cap (0-360°) fourni par le moteur de navigation.
  final double? heading;

  /// Tronçon déjà parcouru (grisé) : index sur le tracé + point accroché.
  final int progressIndex;
  final ll.LatLng? progressPoint;

  /// Actualiser (itinéraire, position). Le bouton n'apparaît que si fourni.
  final Future<void> Function()? onRefresh;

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
  PointAnnotationManager? _driverMgr;
  PointAnnotation? _driverAnn;
  Uint8List? _arrow;
  bool _creating = false;
  Timer? _resume;
  Timer? _anim;
  ll.LatLng? _shownDriver;
  double _bearing = 0;
  PolylineAnnotation? _done;
  bool _doneBusy = false;
  bool _refreshing = false;

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      await widget.onRefresh?.call();
      _sig = '';
      await _draw();
      _userMoved = false;
      await _applyCamera();
    } catch (_) {
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }
  static const _geo = ll.Distance();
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

  Position _p(ll.LatLng l) => Position(l.longitude, l.latitude);

  String _signature() {
    final r = widget.route;
    final route = r.isEmpty
        ? ''
        : '${r.length}${r.first.latitude.toStringAsFixed(5)}'
            '${r[r.length ~/ 2].latitude.toStringAsFixed(5)}'
            '${r[r.length ~/ 2].longitude.toStringAsFixed(5)}'
            '${r.last.latitude.toStringAsFixed(5)}'
            '${r.last.longitude.toStringAsFixed(5)}';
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
    _creating = false;
    _driverMgr = await map.annotations.createPointAnnotationManager();
    await _driverMgr!.setIconRotationAlignment(IconRotationAlignment.MAP);
    await _driverMgr!.setIconAllowOverlap(true);
    await _driverMgr!.setIconIgnorePlacement(true);
    await _moveDriver(widget.driverPosition, animate: false);
    await _draw();
    await _applyCamera();
  }

  Future<Uint8List> _buildArrow() async {
    const s = 128.0;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    const center = Offset(s / 2, s / 2);
    c.drawCircle(center, 58, Paint()..color = const Color(0x22D4AF37));
    c.drawCircle(center, 42, Paint()..color = const Color(0x44D4AF37));
    final path = Path()
      ..moveTo(s / 2, 18)
      ..lineTo(s / 2 + 32, s - 28)
      ..lineTo(s / 2, s - 46)
      ..lineTo(s / 2 - 32, s - 28)
      ..close();
    c.drawShadow(path, Colors.black, 6, true);
    c.drawPath(
      path,
      Paint()
        ..color = LuxoraColors.obsidian
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeJoin = StrokeJoin.round,
    );
    c.drawPath(path, Paint()..color = LuxoraColors.champagne);
    c.drawLine(
      const Offset(s / 2, 30),
      const Offset(s / 2, s - 50),
      Paint()
        ..color = const Color(0x66FFFFFF)
        ..strokeWidth = 3,
    );
    final img = await rec.endRecording().toImage(s.toInt(), s.toInt());
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    return bd!.buffer.asUint8List();
  }

  Future<void> _moveDriver(ll.LatLng? target, {bool animate = true}) async {
    final mgr = _driverMgr;
    if (mgr == null || target == null) return;
    final from = _shownDriver;
    if (_driverAnn == null) {
      if (_creating) return;
      _creating = true;
      _arrow ??= await _buildArrow();
      _driverAnn = await mgr.create(PointAnnotationOptions(
        geometry: Point(coordinates: _p(target)),
        image: _arrow,
        iconSize: 0.8,
        iconRotate: _bearing,
      ));
      _shownDriver = target;
      _creating = false;
      return;
    }
    _anim?.cancel();
    if (!animate || from == null) {
      final a = _driverAnn!;
      a.geometry = Point(coordinates: _p(target));
      a.iconRotate = _bearing;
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
        a.iconRotate = _bearing;
        try {
          await mgr.update(a);
        } catch (_) {}
      }
      _shownDriver = ll.LatLng(lat, lng);
      if (i >= steps) t.cancel();
    });
  }

  @override
  void dispose() {
    _anim?.cancel();
    _resume?.cancel();
    super.dispose();
  }

  bool _drawing = false;
  bool _redraw = false;

  Future<void> _draw() async {
    if (_drawing) {
      _redraw = true;
      return;
    }
    _drawing = true;
    try {
      do {
        _redraw = false;
        await _drawNow();
      } while (_redraw);
    } catch (e) {
      debugPrint('MAP draw: $e');
    } finally {
      _drawing = false;
    }
  }

  Future<void> _drawNow() async {
    final lines = _lines, circles = _circles;
    if (lines == null || circles == null) return;
    _sig = _signature();

    await lines.deleteAll();
    await circles.deleteAll();
    _done = null;

    if (widget.route.length >= 2) {
      final coords = [for (final p in widget.route) _p(p)];
      await lines.create(PolylineAnnotationOptions(
        geometry: LineString(coordinates: coords),
        lineColor: LuxoraColors.obsidian.value,
        lineWidth: 9,
      ));
      final cg = widget.congestion;
      if (cg.isNotEmpty && cg.length == coords.length - 1) {
        final segs = <PolylineAnnotationOptions>[];
        var start = 0;
        for (var i = 1; i <= cg.length; i++) {
          if (i == cg.length || cg[i] != cg[start]) {
            segs.add(PolylineAnnotationOptions(
              geometry: LineString(coordinates: coords.sublist(start, i + 1)),
              lineColor: _congestionColor(cg[start]),
              lineWidth: 5,
            ));
            start = i;
          }
        }
        // Un seul envoi : le tracé apparaît d'un bloc, sans morceaux mélangés.
        await lines.createMulti(segs);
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
    await _updateDone();
  }

  Future<void> _updateDone() async {
    final lines = _lines;
    final pt = widget.progressPoint;
    if (lines == null || pt == null || widget.route.length < 2 || _doneBusy) {
      return;
    }
    _doneBusy = true;
    try {
      final idx =
          widget.progressIndex.clamp(0, widget.route.length - 1).toInt();
      final coords = [
        for (var i = 0; i <= idx; i++) _p(widget.route[i]),
        _p(pt),
      ];
      if (coords.length < 2) return;
      final geom = LineString(coordinates: coords);
      if (_done == null) {
        _done = await lines.create(PolylineAnnotationOptions(
          geometry: geom,
          lineColor: 0xFF8A8A8A,
          lineWidth: 9,
          lineOpacity: 0.9,
        ));
      } else {
        _done!.geometry = geom;
        await lines.update(_done!);
      }
    } catch (_) {
      _done = null;
    } finally {
      _doneBusy = false;
    }
  }

  double _blend(double from, double to) {
    final d = ((to - from + 540) % 360) - 180;
    return (from + d * 0.5 + 360) % 360;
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
      CameraOptions(center: Point(coordinates: _p(_geo.offset(pos, 35, _bearing))), zoom: 16.5, pitch: 50, bearing: _bearing),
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
    if (widget.heading != null) _bearing = _blend(_bearing, widget.heading!);

    if (old.driverPosition != widget.driverPosition) {
      final n = widget.driverPosition;
      final o = old.driverPosition;
      if (widget.heading == null && n != null && o != null && _geo(o, n) > 4) {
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

    if (old.progressIndex != widget.progressIndex ||
        old.progressPoint != widget.progressPoint) {
      if (!_drawing) _updateDone();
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
            onPointerUp: (_) {
              if (!widget.followDriver) return;
              _resume?.cancel();
              _resume = Timer(const Duration(seconds: 8), () {
                if (!mounted) return;
                setState(() {
                  _follow = true;
                  _userMoved = false;
                });
                _applyCamera();
              });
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
            top: 196,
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
        if (widget.onRefresh != null)
          Positioned(
            top: 136,
            right: 16,
            child: SafeArea(
              child: Material(
                color: LuxoraColors.obsidian,
                shape: const CircleBorder(
                  side: BorderSide(color: LuxoraColors.champagne),
                ),
                child: IconButton(
                  tooltip: 'Actualiser',
                  onPressed: _refreshing ? null : _refresh,
                  icon: _refreshing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: LuxoraColors.champagne,
                          ),
                        )
                      : const Icon(Icons.refresh_rounded,
                          color: LuxoraColors.champagne),
                ),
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
