import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import 'package:latlong2/latlong.dart';

import '../../foundations/colors/luxora_colors.dart';

/// Style de carte LUXORA.
enum LuxoraMapStyle {
  /// Style clair proche de Google Maps (recommandé).
  voyager,

  /// Style gris minimaliste.
  positron,

  /// Style sombre premium (LUXORA signature).
  dark,
}

/// Carte signature LUXORA — OpenStreetMap avec thème configurable.
class LuxoraMap extends StatelessWidget {
  const LuxoraMap({
    super.key,
    required this.center,
    this.initialZoom = 14,
    this.markers = const [],
    this.polylines = const [],
    this.onTap,
    this.interactive = true,
    this.showAttribution = true,
    this.borderRadius,
    this.mapController,
    this.style = LuxoraMapStyle.voyager,
  });

  final LatLng center;
  final double initialZoom;
  final List<Marker> markers;
  final List<Polyline> polylines;
  final void Function(TapPosition, LatLng)? onTap;
  final bool interactive;
  final bool showAttribution;
  final BorderRadius? borderRadius;
  final MapController? mapController;
  final LuxoraMapStyle style;

  static const _mapboxToken = String.fromEnvironment('MAPBOX_TOKEN');

  String get _tileUrl {
    // Fonds Mapbox (mêmes données que la carte de suivi), CARTO en secours.
    if (_mapboxToken.isNotEmpty) {
      final id = switch (style) {
        LuxoraMapStyle.voyager => 'streets-v12',
        LuxoraMapStyle.positron => 'light-v11',
        LuxoraMapStyle.dark => 'dark-v11',
      };
      return 'https://api.mapbox.com/styles/v1/mapbox/$id/tiles/256/{z}/{x}/{y}@2x?access_token=$_mapboxToken';
    }
    switch (style) {
      case LuxoraMapStyle.voyager:
        // Style clair, rues visibles, proche de Google Maps
        return 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png';
      case LuxoraMapStyle.positron:
        // Style gris clair minimaliste
        return 'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}.png';
      case LuxoraMapStyle.dark:
        // Style sombre signature LUXORA
        return 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png';
    }
  }

  @override
  Widget build(BuildContext context) {
    final map = FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: center,
        initialZoom: initialZoom,
        onTap: onTap,
        interactionOptions: InteractionOptions(
          flags: interactive
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: _tileUrl,
          subdomains: const ['a', 'b', 'c', 'd'],
          userAgentPackageName: 'com.luxora.luxora',
          tileProvider: NetworkTileProvider(),
          maxZoom: 19,
        ),
        if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
        if (markers.isNotEmpty) MarkerLayer(markers: markers),
        if (showAttribution)
          RichAttributionWidget(
            alignment: AttributionAlignment.bottomLeft,
            attributions: [
              TextSourceAttribution(
                'OpenStreetMap',
                onTap: () {},
              ),
              TextSourceAttribution(
                _mapboxToken.isNotEmpty ? 'Mapbox' : 'CARTO',
                onTap: () {},
              ),
            ],
          ),
      ],
    );

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: map);
    }
    return map;
  }
}

/// Marqueur signature LUXORA (bordure or, fond obsidienne).
///
/// Visible sur tous les fonds (clair ou sombre).
class LuxoraMapMarker extends StatelessWidget {
  const LuxoraMapMarker({
    super.key,
    this.icon = Icons.location_on_rounded,
    this.isPrimary = true,
    this.size = 40,
  });

  final IconData icon;
  final bool isPrimary;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent =
        isPrimary ? LuxoraColors.champagne : LuxoraColors.textPrimary;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: LuxoraColors.obsidian,
        shape: BoxShape.circle,
        border: Border.all(color: accent, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
          BoxShadow(
            color: accent.withOpacity(0.4),
            blurRadius: 16,
            spreadRadius: -2,
          ),
        ],
      ),
      child: Icon(
        icon,
        size: size * 0.5,
        color: accent,
      ),
    );
  }
}
