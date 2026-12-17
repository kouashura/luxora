import 'package:luxora_driver/features_driver/driver_profile/presentation/providers/driver_profile_provider.dart';
import 'package:flutter/material.dart';
import 'package:luxora_driver/features_driver/wallet/presentation/widgets/low_balance_banner.dart';
import '../../../driver_profile/presentation/widgets/profile_incomplete_banner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../providers/driver_stats_provider.dart';
import '../providers/driver_status_provider.dart';
import '../../../ride_requests/presentation/providers/ride_requests_provider.dart';
import '../../../ride_requests/presentation/widgets/incoming_ride_card.dart';
import '../../../../core/services/ride_alert_service.dart';
import '../widgets/driver_map.dart';
import '../widgets/driver_status_toggle.dart';

class DriverHomePage extends ConsumerWidget {
  const DriverHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(driverStatusProvider);
    final statsAsync = ref.watch(driverStatsProvider);

    // Sonnerie à chaque nouvelle demande (chauffeur en ligne)
    ref.listen(pendingRideRequestsProvider, (prev, next) {
      final alert = ref.read(rideAlertServiceProvider);
      final ids =
          (next.valueOrNull ?? const []).map((r) => r.bookingId).toSet();
      final before =
          (prev?.valueOrNull ?? const []).map((r) => r.bookingId).toSet();

      if (ids.isEmpty || !ref.read(driverStatusProvider).isOnline) {
        alert.stop();
      } else if (ids.difference(before).isNotEmpty) {
        alert.start();
      }
    });

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),

              // Header
              Row(
                children: [
                  Text(
                    'ACCUEIL',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: status.isOnline
                          ? LuxoraColors.success
                          : LuxoraColors.error,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    status.isOnline ? 'EN LIGNE' : 'HORS LIGNE',
                    style: LuxoraTextStyles.caption.copyWith(
                      fontSize: 10,
                      color: status.isOnline
                          ? LuxoraColors.success
                          : LuxoraColors.textTertiary,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              Text(
                'Bonjour,\n${ref.watch(driverProfileProvider).valueOrNull?.firstName ?? 'Chauffeur'}.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
              ),

              const SizedBox(height: 8),

              Text(
                status.isOnline
                    ? 'Vous êtes en ligne. En attente de courses…'
                    : 'Activez votre statut pour recevoir des courses.',
                style: LuxoraTextStyles.bodyMedium,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              // Toggle
              const DriverStatusToggle(),

              const SizedBox(height: 16),

              // Demandes entrantes
              const ProfileIncompleteBanner(),
              const _IncomingRidesSection(),

              const SizedBox(height: 16),

              // Stats
              statsAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
                data: (stats) => Row(
                  children: [
                    _StatCard(
                      icon: Icons.attach_money_rounded,
                      label: 'Aujourd\'hui',
                      value:
                          '${stats.earningsToday.toStringAsFixed(0)} F',
                    ),
                    const SizedBox(width: 8),
                    _StatCard(
                      icon: Icons.receipt_long_rounded,
                      label: 'Courses',
                      value: '${stats.tripsToday}',
                    ),
                    const SizedBox(width: 8),
                    _StatCard(
                      icon: Icons.star_rounded,
                      label: 'Note',
                      value: stats.rating.toStringAsFixed(2),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Carte
              SizedBox(
                height: 240,
                child: DriverMap(
                  center: status.lastPosition != null
                      ? LatLng(
                          status.lastPosition!.latitude,
                          status.lastPosition!.longitude,
                        )
                      : null,
                ),
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              Center(
                child: Text(
                  status.isOnline
                      ? 'En attente d\'une course…'
                      : 'Aucune course pour le moment.',
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    color: LuxoraColors.textTertiary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: LuxoraColors.champagne),
            const SizedBox(height: 8),
            Text(
              value,
              style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: LuxoraTextStyles.caption.copyWith(
                fontSize: 9,
                color: LuxoraColors.textTertiary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}


class _IncomingRidesSection extends ConsumerWidget {
  const _IncomingRidesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requestsAsync = ref.watch(pendingRideRequestsProvider);
    final actionState = ref.watch(rideActionProvider);
    ref.listen(rideActionProvider, (prev, next) {
      final msg = next.error;
      if (msg != null && msg != prev?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    });

    return requestsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (requests) {
        if (requests.isEmpty) return const LowBalanceBanner();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'DEMANDES ENTRANTES',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            for (final request in requests) ...[
              IncomingRideCard(
                request: request,
                isProcessing: actionState.processingIds
                    .contains(request.bookingId),
                onAccept: () async {
                  final ok = await ref
                      .read(rideActionProvider.notifier)
                      .accept(request);
                  if (ok && context.mounted) {
                    context.go('/home/ride/active');
                  }
                },
                onDecline: () async {
                  await ref
                      .read(rideActionProvider.notifier)
                      .decline(request);
                },
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}
