import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:latlong2/latlong.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';

class DriverMap extends StatelessWidget {
  const DriverMap({super.key, this.center, this.zoom = 15});

  final LatLng? center;
  final double zoom;

  @override
  Widget build(BuildContext context) {
    final mapCenter = center ?? const LatLng(5.3599517, -4.0082563);

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: FlutterMap(
        options: MapOptions(
          initialCenter: mapCenter,
          initialZoom: zoom,
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
          ),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.luxora.driver',
            tileProvider: CancellableNetworkTileProvider(),
          ),
          if (center != null)
            MarkerLayer(
              markers: [
                Marker(
                  point: center!,
                  width: 40,
                  height: 40,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: LuxoraColors.champagne,
                      border: Border.all(
                        color: LuxoraColors.obsidian,
                        width: 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: LuxoraColors.champagne.withOpacity(0.4),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.directions_car_rounded,
                      size: 18,
                      color: LuxoraColors.obsidian,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
