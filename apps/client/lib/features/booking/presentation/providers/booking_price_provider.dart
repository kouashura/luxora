import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../../core/services/pricing_service.dart';
import '../../../../core/services/routing_service.dart';
import 'destination_provider.dart';

final pricingServiceProvider =
    Provider<PricingService>((ref) => const PricingService());

const _api = String.fromEnvironment('OTP_API_URL');
const _classes = ['berline', 'suv', 'van', 'prestige', 'limousine'];

String _classOf(String vehicleId) {
  final id = vehicleId.toLowerCase();
  for (final k in _classes) {
    if (id.contains(k)) return k;
  }
  return 'berline';
}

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

/// Devis calculé par le serveur (demande locale, bouchons, horaires, pluie…),
/// garanti 5 minutes. Renouvelé toutes les 4 minutes tant que l'écran est ouvert.
class ServerQuote {
  const ServerQuote({
    required this.id,
    required this.prices,
    required this.reasons,
    required this.surge,
  });

  final String id;
  final Map<String, PriceBreakdown> prices;
  final List<String> reasons;
  final double surge;
}

final serverQuoteProvider =
    FutureProvider.autoDispose<ServerQuote?>((ref) async {
  final pickup = ref.watch(selectedPickupProvider);
  final dest = ref.watch(selectedDestinationProvider);
  if (dest == null || _api.isEmpty) return null;
  final stops = ref.watch(selectedStopsProvider);
  final timer = Timer(const Duration(minutes: 4), () => ref.invalidateSelf());
  ref.onDispose(timer.cancel);
  try {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final token = await user.getIdToken();
    final r = await http
        .post(
          Uri.parse('$_api/rides/quote'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'pickup': {'lat': pickup.latitude, 'lng': pickup.longitude},
            'destination': {
              'lat': dest.latLng.latitude,
              'lng': dest.latLng.longitude,
            },
            'stops': [
              for (final s in stops)
                {'lat': s.latLng.latitude, 'lng': s.latLng.longitude},
            ],
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) {
      debugPrint('DEVIS serveur ${r.statusCode}');
      return null;
    }
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final prices = <String, PriceBreakdown>{};
    ((j['prices'] as Map?) ?? const {}).forEach((k, v) {
      final m = v as Map;
      prices['$k'] = PriceBreakdown(
        base: (m['base'] as num).toDouble(),
        distance: (m['distance'] as num).toDouble(),
        time: (m['time'] as num).toDouble(),
        classMultiplier: (m['mult'] as num).toDouble(),
        surge: (m['surge'] as num).toDouble(),
        total: (m['total'] as num).toInt(),
        minimumApplied: m['minimumApplied'] == true,
      );
    });
    if (prices.isEmpty) return null;
    return ServerQuote(
      id: j['quoteId'] as String,
      prices: prices,
      reasons: ((j['reasons'] as List?) ?? const []).cast<String>(),
      surge: ((j['surge'] as num?) ?? 1).toDouble(),
    );
  } catch (e) {
    debugPrint('DEVIS serveur indisponible: $e');
    return null;
  }
});

/// Raisons du prix (« Heure de pointe ×1,2 · Bouchons +12 min »), null si aucune.
final quoteReasonProvider = Provider.autoDispose<String?>((ref) {
  final r = ref.watch(serverQuoteProvider).valueOrNull?.reasons ?? const [];
  return r.isEmpty ? null : r.join(' · ');
});

/// Prix en FCFA pour une gamme : devis serveur, sinon calcul local de secours.
final bookingQuoteProvider = Provider.autoDispose
    .family<PriceBreakdown?, String>((ref, vehicleId) {
  final server = ref.watch(serverQuoteProvider);
  final s = server.valueOrNull?.prices[_classOf(vehicleId)];
  if (s != null) return s;
  if (server.isLoading) return null;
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
