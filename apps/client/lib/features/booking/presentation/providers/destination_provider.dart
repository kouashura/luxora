import 'package:geolocator/geolocator.dart';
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


/// Remplace le départ (Plateau par défaut) par la vraie position du client.
Future<void> refreshPickupFromGps(WidgetRef ref) async {
  try {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return;
    }
    final pos = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 8),
    );
    ref.read(selectedPickupProvider.notifier).state =
        LatLng(pos.latitude, pos.longitude);
  } catch (_) {}
}

/// Nombre maximum d'arrêts entre le départ et la destination.
const int kMaxStops = 3;

/// Arrêts intermédiaires choisis, dans l'ordre de passage.
final selectedStopsProvider =
    StateProvider<List<SelectedDestination>>((ref) => const []);

/// Départ choisi à la main (null = position actuelle du client).
final chosenPickupProvider =
    StateProvider<SelectedDestination?>((ref) => null);

/// Passager quand la course est commandée pour un proche.
class Passenger {
  const Passenger({required this.name, required this.phone});
  final String name;
  final String phone; // format +225XXXXXXXXXX
}

final passengerProvider = StateProvider<Passenger?>((ref) => null);

/// Position GPS actuelle du client (null si refusée ou indisponible).
Future<LatLng?> currentGpsPosition() async {
  try {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return null;
    }
    final pos = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 8),
    );
    return LatLng(pos.latitude, pos.longitude);
  } catch (_) {
    return null;
  }
}

/// Numéro ivoirien à 10 chiffres -> +225XXXXXXXXXX (null si invalide).
String? normalizeCiPhone(String raw) {
  var d = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (d.startsWith('+225')) {
    d = d.substring(4);
  } else if (d.startsWith('00225')) {
    d = d.substring(5);
  }
  d = d.replaceAll('+', '');
  if (!RegExp(r'^(01|05|07|21|25|27)[0-9]{8}$').hasMatch(d)) return null;
  return '+225$d';
}
