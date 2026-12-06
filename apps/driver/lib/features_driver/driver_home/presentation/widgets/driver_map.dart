import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';

class DriverMap extends StatefulWidget {
  const DriverMap({super.key, this.center, this.zoom = 15});

  final LatLng? center;
  final double zoom;

  @override
  State<DriverMap> createState() => _DriverMapState();
}

class _DriverMapState extends State<DriverMap> {
  static const _fallback = LatLng(5.3599517, -4.0082563);

  MapboxMap? _map;
  CircleAnnotationManager? _circles;

  Point _pt(LatLng l) =>
      Point(coordinates: Position(l.longitude, l.latitude));

  Future<void> _onMapCreated(MapboxMap map) async {
    _map = map;
    await map.gestures.updateSettings(
      GesturesSettings(rotateEnabled: false, pitchEnabled: false),
    );
    await map.compass.updateSettings(CompassSettings(enabled: false));
    await map.scaleBar.updateSettings(ScaleBarSettings(enabled: false));
    _circles = await map.annotations.createCircleAnnotationManager();
    await _syncMarker();
  }

  Future<void> _syncMarker() async {
    final manager = _circles;
    if (manager == null) return;
    await manager.deleteAll();

    final c = widget.center;
    if (c == null) return;

    await manager.create(
      CircleAnnotationOptions(
        geometry: _pt(c),
        circleRadius: 10,
        circleColor: LuxoraColors.champagne.value,
        circleStrokeColor: LuxoraColors.obsidian.value,
        circleStrokeWidth: 3,
        circleBlur: 0.1,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant DriverMap old) {
    super.didUpdateWidget(old);
    if (old.center != widget.center) {
      _syncMarker();
      final c = widget.center;
      if (c != null) {
        _map?.flyTo(
          CameraOptions(center: _pt(c), zoom: widget.zoom),
          MapAnimationOptions(duration: 800),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: MapWidget(
        key: const ValueKey('driverMap'),
        styleUri: MapboxStyles.DARK,
        cameraOptions: CameraOptions(
          center: _pt(widget.center ?? _fallback),
          zoom: widget.zoom,
        ),
        onMapCreated: _onMapCreated,
      ),
    );
  }
}
