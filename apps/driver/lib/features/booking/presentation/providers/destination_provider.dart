import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

/// Destination sélectionnée (avec coordonnées).
class SelectedDestination {
  const SelectedDestination({
    required this.label,
    required this.latLng,
  });

  final String label;
  final LatLng latLng;
}

/// Destination courante (null si pas encore choisie).
final selectedDestinationProvider =
    StateProvider<SelectedDestination?>((ref) => null);

/// Pickup courant (Position actuelle par défaut).
final selectedPickupProvider = StateProvider<LatLng>((ref) {
  return const LatLng(5.3242, -4.0211); // Plateau Abidjan
});
