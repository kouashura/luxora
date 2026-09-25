import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

/// Position par défaut — Abidjan, Côte d'Ivoire.
///
/// Plateau : quartier central des affaires.
/// Coordonnées : 5.3242° N, 4.0211° W
final currentPositionProvider = Provider<LatLng>((ref) {
  return const LatLng(5.3242, -4.0211);
});

/// Zoom initial de la carte.
final mapZoomProvider = Provider<double>((ref) => 13.0);
