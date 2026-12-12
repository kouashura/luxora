import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:luxora_driver/core/firebase/providers/current_user_provider.dart';
import 'package:luxora_driver/features_driver/ride_requests/domain/entities/ride_request.dart';
import 'package:luxora_driver/features_driver/ride_requests/presentation/providers/ride_requests_provider.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../domain/entities/active_ride.dart';

const _api = String.fromEnvironment('OTP_API_URL');
bool _sheetOpen = false;

final chainOffersProvider =
    StreamProvider.autoDispose<List<RideRequest>>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref
      .watch(rideRequestsRepositoryProvider)
      .watchPendingRequests(uid)
      .map((l) => l.where((r) => !r.declinedBy.contains(uid)).toList());
});

Future<String?> _queue(String bookingId) async {
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  if (token == null) return 'Session expirée : reconnectez-vous.';
  try {
    final r = await http
        .post(
          Uri.parse('$_api/rides/queue'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'bookingId': bookingId}),
        )
        .timeout(const Duration(seconds: 30));
    if (r.statusCode == 200) return null;
    try {
      final m = jsonDecode(r.body) as Map<String, dynamic>;
      return (m['message'] ?? 'Impossible de réserver cette course.')
          .toString();
    } catch (_) {
      return 'Impossible de réserver cette course.';
    }
  } catch (_) {
    return 'Connexion instable. Réessayez.';
  }
}

/// Invisible : ouvre une feuille quand une offre « course suivante »
/// arrive pendant que le chauffeur est en course.
class ChainOfferListener extends ConsumerWidget {
  const ChainOfferListener({super.key, required this.ride});
  final ActiveRide ride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<List<RideRequest>>>(chainOffersProvider,
        (prev, next) {
      final list = next.valueOrNull ?? const <RideRequest>[];
      if (list.isEmpty || _sheetOpen) return;
      if (ride.status != ActiveRideStatus.inProgress) return;
      _sheetOpen = true;
      showModalBottomSheet<void>(
        context: context,
        isDismissible: false,
        enableDrag: false,
        backgroundColor: Colors.transparent,
        builder: (_) => const _OfferSheet(),
      ).whenComplete(() => _sheetOpen = false);
    });
    return const SizedBox.shrink();
  }
}

class _OfferSheet extends ConsumerStatefulWidget {
  const _OfferSheet();
  @override
  ConsumerState<_OfferSheet> createState() => _OfferSheetState();
}

class _OfferSheetState extends ConsumerState<_OfferSheet> {
  bool _busy = false;
  bool _closing = false;
  String? _err;

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final offers =
        ref.watch(chainOffersProvider).valueOrNull ?? const <RideRequest>[];
    if (offers.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
      return const SizedBox.shrink();
    }
    final o = offers.first;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      decoration: const BoxDecoration(
        color: LuxoraColors.obsidian,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Course suivante',
                style: TextStyle(
                    color: LuxoraColors.champagne,
                    fontSize: 18,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
                'Réservez-la : elle démarrera dès la fin de la course en cours.',
                style: TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 14),
            Text('Départ : ${o.pickupAddress}',
                style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 4),
            Text('Arrivée : ${o.destinationAddress}',
                style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 4),
            Text('${o.estimatedPrice.toStringAsFixed(0)} F',
                style: const TextStyle(
                    color: LuxoraColors.champagne,
                    fontSize: 20,
                    fontWeight: FontWeight.w700)),
            if (_err != null) ...[
              const SizedBox(height: 8),
              Text(_err!, style: const TextStyle(color: Colors.redAccent)),
            ],
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          final uid = ref.read(firebaseUidProvider);
                          if (uid == null) return;
                          setState(() => _busy = true);
                          await ref
                              .read(rideRequestsRepositoryProvider)
                              .declineRide(
                                  bookingId: o.bookingId, driverId: uid);
                        },
                  child: const Text('Refuser'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LuxoraColors.champagne,
                    foregroundColor: LuxoraColors.obsidian,
                  ),
                  onPressed: _busy
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          setState(() {
                            _busy = true;
                            _err = null;
                          });
                          final e = await _queue(o.bookingId);
                          if (!mounted) return;
                          if (e == null) {
                            _close();
                            messenger.showSnackBar(const SnackBar(
                                content: Text(
                                    'Course réservée : elle démarrera après celle-ci.')));
                          } else {
                            setState(() {
                              _busy = false;
                              _err = e;
                            });
                          }
                        },
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Réserver'),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
