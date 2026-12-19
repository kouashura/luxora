import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/pricing_service.dart';
import '../../../../core/services/routing_service.dart';
import 'destination_provider.dart';

final pricingServiceProvider =
    Provider<PricingService>((ref) => const PricingService());

/// Itineraire reel (distance, duree) entre le depart et la destination.
final bookingRouteProvider =
    FutureProvider.autoDispose<RouteResult?>((ref) async {
  final pickup = ref.watch(selectedPickupProvider);
  final dest = ref.watch(selectedDestinationProvider);
  if (dest == null) return null;
  final stops = ref.watch(selectedStopsProvider);
  return RoutingService().getRoute(
    origin: pickup,
    destination: dest.latLng,
    via: [for (final s in stops) s.latLng],
  );
});

/// Prix en FCFA pour une gamme (null tant que l'itineraire est inconnu).
final bookingQuoteProvider = Provider.autoDispose
    .family<PriceBreakdown?, String>((ref, vehicleId) {
  final route = ref.watch(bookingRouteProvider).valueOrNull;
  if (route == null) return null;
  final demand = ref.watch(demandProvider).valueOrNull;
  return ref.watch(pricingServiceProvider).quote(
        distanceKm: route.distanceMeters / 1000,
        durationMin: route.durationSeconds / 60,
        vehicleId: vehicleId,
        pendingRequests: demand?.pending ?? 0,
        onlineDrivers: demand?.online ?? 1,
      );
});

/// Texte du prix d'une gamme ("3 200 F" ou "..." pendant le calcul).
String priceLabel(WidgetRef ref, String vehicleId) {
  final q = ref.watch(bookingQuoteProvider(vehicleId));
  return q == null ? '...' : PricingService.format(q.total);
}

/// Offre choisie par le client (null = prix calcule).
final bookingOfferProvider = StateProvider.autoDispose<int?>((ref) => null);

/// Courses en attente / chauffeurs en ligne (0 / 1 si lecture refusee).
final demandProvider =
    FutureProvider.autoDispose<({int pending, int online})>((ref) async {
  try {
    final db = FirebaseFirestore.instance;
    final pending = await db
        .collection('bookings')
        .where('status', isEqualTo: 'pending')
        .count()
        .get();
    final online = await db
        .collection('drivers')
        .where('isOnline', isEqualTo: true)
        .count()
        .get();
    final r = (pending: pending.count ?? 0, online: online.count ?? 0);
    debugPrint('DEMAND pending=${r.pending} online=${r.online}');
    return r;
  } catch (e) {
    debugPrint('DEMAND indisponible: $e');
    return (pending: 0, online: 1);
  }
});
