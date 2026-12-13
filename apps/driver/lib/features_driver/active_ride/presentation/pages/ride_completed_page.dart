import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';

/// Lit un booking terminé depuis Firestore.
final _bookingProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>?, String>(
  (ref, bookingId) async {
    final snap = await FirebaseFirestore.instance
        .collection('bookings')
        .doc(bookingId)
        .get();
    return snap.data();
  },
);

class RideCompletedPage extends ConsumerWidget {
  const RideCompletedPage({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingAsync = ref.watch(_bookingProvider(bookingId));

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      appBar: const LuxoraAppBar(
        forceBackButton: false,
        overline: 'COURSE TERMINÉE',
        title: 'Fin de course',
      ),
      body: bookingAsync.when(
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
        data: (data) {
          if (data == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Réservation introuvable.',
                  style: LuxoraTextStyles.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          // ─── Extraction des données ─────────────
          final estimatedPrice =
              (data['estimatedPrice'] as num?)?.toDouble() ?? 0;
          final waitingCost = (data['waitingCost'] as num?)?.toDouble() ?? 0;
          final finalPrice = (data['finalPrice'] as num?)?.toDouble() ??
              (estimatedPrice + waitingCost);

          final commissionRate =
              (data['commissionRate'] as num?)?.toDouble() ?? 0.15;
          final commission = finalPrice * commissionRate;
          final net = finalPrice - commission;

          final distanceKm = (data['distanceKm'] as num?)?.toDouble();
          final durationMin = (data['durationMin'] as num?)?.toInt();
          final waitingMin = (data['waitingMinutes'] as num?)?.toInt() ?? 0;
          final pauseCost = (data['pauseCost'] as num?)?.toDouble() ?? 0;
          final pauseMin = ((data['pauseSeconds'] as num?)?.toInt() ?? 0) ~/ 60;
          final clientName = data['clientName'] as String?;
          final endedEarly = data['endedEarly'] == true;
          final fullPriceAnnounced = (data['fullPrice'] as num?)?.toDouble();

          final completedAt =
              (data['completedAt'] as Timestamp?)?.toDate() ?? DateTime.now();

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 32),

                  // ─── Icône succès ──────────────────
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: LuxoraColors.success.withOpacity(0.1),
                        border: Border.all(
                          color: LuxoraColors.success.withOpacity(0.4),
                          width: 1,
                        ),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 48,
                        color: LuxoraColors.success,
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  Text(
                    'Course\nterminée.',
                    style:
                        LuxoraTextStyles.displayMedium.copyWith(fontSize: 32),
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 12),

                  Text(
                    'Merci pour votre service.',
                    style: LuxoraTextStyles.bodyMedium,
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: LuxoraSpacing.xl),

                  // ─── Montant net ────────────────────
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: LuxoraColors.graphite,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: LuxoraColors.champagne.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'VOUS AVEZ GAGNÉ',
                          style: LuxoraTextStyles.overline.copyWith(
                            fontSize: 9,
                            color: LuxoraColors.textTertiary,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${net.toStringAsFixed(0)} F',
                          style: LuxoraTextStyles.displayMedium.copyWith(
                            fontSize: 44,
                            color: LuxoraColors.champagne,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Net après commission',
                          style: LuxoraTextStyles.bodySmall.copyWith(
                            fontSize: 11,
                            color: LuxoraColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: LuxoraSpacing.lg),

                  // ─── Détails ────────────────────────
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: LuxoraColors.graphite,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        _DetailRow(
                          label: endedEarly ? 'Course écourtée' : 'Prix course',
                          value:
                              '${(finalPrice - waitingCost - pauseCost).toStringAsFixed(0)} F',
                        ),
                        if (endedEarly && fullPriceAnnounced != null) ...[
                          const Divider(
                              color: LuxoraColors.divider, height: 24),
                          _DetailRow(
                            label: 'Prix annoncé',
                            value: '${fullPriceAnnounced.toStringAsFixed(0)} F',
                            valueColor: LuxoraColors.textSecondary,
                          ),
                        ],
                        if (waitingCost > 0) ...[
                          const Divider(
                            color: LuxoraColors.divider,
                            height: 24,
                          ),
                          _DetailRow(
                            label: 'Attente ($waitingMin min)',
                            value: '+ ${waitingCost.toStringAsFixed(0)} F',
                            valueColor: LuxoraColors.champagne,
                          ),
                        ],
                        const Divider(
                          color: LuxoraColors.divider,
                          height: 24,
                        ),
                        if (pauseCost > 0) ...[
                          _DetailRow(
                            label: 'Pause ($pauseMin min)',
                            value: '+ ${pauseCost.toStringAsFixed(0)} F',
                            valueColor: LuxoraColors.champagne,
                          ),
                          const Divider(
                            color: LuxoraColors.divider,
                            height: 24,
                          ),
                        ],
                        _DetailRow(
                          label: 'Total',
                          value: '${finalPrice.toStringAsFixed(0)} F',
                        ),
                        const Divider(
                          color: LuxoraColors.divider,
                          height: 24,
                        ),
                        _DetailRow(
                          label: 'Commission (20%)',
                          value: '- ${commission.toStringAsFixed(0)} F',
                          valueColor: LuxoraColors.error,
                        ),
                        if (distanceKm != null) ...[
                          const Divider(
                            color: LuxoraColors.divider,
                            height: 24,
                          ),
                          _DetailRow(
                            label: 'Distance',
                            value: '${distanceKm.toStringAsFixed(1)} km',
                          ),
                        ],
                        if (durationMin != null) ...[
                          const Divider(
                            color: LuxoraColors.divider,
                            height: 24,
                          ),
                          _DetailRow(
                            label: 'Durée',
                            value: '$durationMin min',
                          ),
                        ],
                        const Divider(
                          color: LuxoraColors.divider,
                          height: 24,
                        ),
                        _DetailRow(
                          label: 'Date',
                          value: DateFormat('dd MMM yyyy · HH:mm', 'fr')
                              .format(completedAt),
                        ),
                        if (clientName != null) ...[
                          const Divider(
                            color: LuxoraColors.divider,
                            height: 24,
                          ),
                          _DetailRow(
                            label: 'Client',
                            value: clientName,
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: LuxoraSpacing.xl),

                  // ─── Bouton Fin ─────────────────────
                  LuxoraPrimaryButton(
                    label: 'Terminer',
                    icon: Icons.check_circle_rounded,
                    onPressed: () {
                      context.go(RouteNames.driverHome);
                    },
                  ),

                  const SizedBox(height: LuxoraSpacing.xxxl),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: LuxoraTextStyles.bodySmall.copyWith(
              fontSize: 13,
              color: LuxoraColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: LuxoraTextStyles.labelLarge.copyWith(
              fontSize: 13,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}
