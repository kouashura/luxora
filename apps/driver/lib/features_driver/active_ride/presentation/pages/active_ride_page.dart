import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/active_ride.dart';
import '../providers/active_ride_provider.dart';
import '../widgets/active_ride_card.dart';
import '../widgets/ride_actions_bar.dart';

const int _kWaitingRate = 500;
const int _kFreeWaitingMinutes = 3;

class ActiveRidePage extends ConsumerStatefulWidget {
  const ActiveRidePage({super.key});

  @override
  ConsumerState<ActiveRidePage> createState() => _ActiveRidePageState();
}

class _ActiveRidePageState extends ConsumerState<ActiveRidePage> {
  bool _hasNavigated = false;

  @override
  Widget build(BuildContext context) {
    // ✅ Détecte la fin de course et navigue une seule fois
    ref.listen<AsyncValue<ActiveRide?>>(
      activeRideProvider,
      (prev, next) {
        final ride = next.valueOrNull;
        if (ride == null) return;
        if (ride.status != ActiveRideStatus.completed) return;
        if (_hasNavigated) return;

        _hasNavigated = true;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          context
              .push('${RouteNames.rideCompleted}?bookingId=${ride.bookingId}');
        });
      },
    );

    final rideAsync = ref.watch(activeRideProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'COURSE EN COURS',
        title: 'Navigation',
      ),
      body: rideAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(
            color: LuxoraColors.champagne,
          ),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Erreur : $e',
              style: LuxoraTextStyles.bodyMedium
                  .copyWith(color: LuxoraColors.error),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (ride) {
          if (ride == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.directions_car_outlined,
                      size: 48,
                      color: LuxoraColors.textTertiary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Aucune course active.',
                      style: LuxoraTextStyles.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                ActiveRideCard(ride: ride),

                // ─── Chrono d'attente (si client a confirmé) ───
                if (ride.status == ActiveRideStatus.waiting &&
                    ride.waitingStartedAt != null) ...[
                  const SizedBox(height: LuxoraSpacing.lg),
                  _WaitingTimer(startedAt: ride.waitingStartedAt!),
                ],

                // ─── Client en attente de confirmation ───
                if (ride.status == ActiveRideStatus.arrived) ...[
                  const SizedBox(height: LuxoraSpacing.lg),
                  const _ClientArrivedBanner(),
                ],

                const Spacer(),
                RideActionsBar(ride: ride),
                const SizedBox(height: LuxoraSpacing.lg),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ─── Bannière "client pas encore confirmé" ───────────────
class _ClientArrivedBanner extends StatelessWidget {
  const _ClientArrivedBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: LuxoraColors.champagne.withOpacity(0.4),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.hourglass_empty_rounded,
            size: 20,
            color: LuxoraColors.champagne,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'En attente de la confirmation du client…',
              style: LuxoraTextStyles.bodySmall.copyWith(
                fontSize: 13,
                color: LuxoraColors.champagne,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Chrono d'attente en temps réel ──────────────────────
class _WaitingTimer extends StatefulWidget {
  const _WaitingTimer({required this.startedAt});

  final DateTime startedAt;

  @override
  State<_WaitingTimer> createState() => _WaitingTimerState();
}

class _WaitingTimerState extends State<_WaitingTimer> {
  Timer? _timer;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    setState(() {
      _elapsed = DateTime.now().difference(widget.startedAt);
    });
  }

  @override
  Widget build(BuildContext context) {
    final totalMin = _elapsed.inMinutes;
    final billedMin = (totalMin - _kFreeWaitingMinutes).clamp(0, 9999);
    final cost = billedMin * _kWaitingRate;
    final freeRemaining = (_kFreeWaitingMinutes - totalMin).clamp(0, 9999);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: billedMin > 0
              ? LuxoraColors.error.withOpacity(0.4)
              : LuxoraColors.champagne.withOpacity(0.4),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.timer_outlined,
                size: 20,
                color:
                    billedMin > 0 ? LuxoraColors.error : LuxoraColors.champagne,
              ),
              const SizedBox(width: 8),
              Text(
                'Client en attente',
                style: LuxoraTextStyles.labelLarge.copyWith(
                  fontSize: 13,
                  color: billedMin > 0
                      ? LuxoraColors.error
                      : LuxoraColors.champagne,
                ),
              ),
              const Spacer(),
              Text(
                '${_elapsed.inMinutes.toString().padLeft(2, '0')}:${(_elapsed.inSeconds % 60).toString().padLeft(2, '0')}',
                style: LuxoraTextStyles.displayMedium.copyWith(
                  fontSize: 22,
                  color: billedMin > 0
                      ? LuxoraColors.error
                      : LuxoraColors.champagne,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (freeRemaining > 0)
            Row(
              children: [
                const Icon(
                  Icons.card_giftcard_rounded,
                  size: 14,
                  color: LuxoraColors.success,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Gratuit : encore $freeRemaining min',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      fontSize: 12,
                      color: LuxoraColors.success,
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$billedMin min × $_kWaitingRate F/min',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      fontSize: 12,
                      color: LuxoraColors.textSecondary,
                    ),
                  ),
                ),
                Text(
                  '${cost.toStringAsFixed(0)} F',
                  style: LuxoraTextStyles.labelLarge.copyWith(
                    fontSize: 14,
                    color: LuxoraColors.error,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
