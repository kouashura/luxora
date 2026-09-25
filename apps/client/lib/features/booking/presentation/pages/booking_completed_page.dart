import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/route_names.dart';
import '../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../../data/services/booking_actions_provider.dart';
import '../providers/booking_provider.dart';
import '../providers/tracking_provider.dart';

class BookingCompletedPage extends ConsumerStatefulWidget {
  const BookingCompletedPage({super.key});

  @override
  ConsumerState<BookingCompletedPage> createState() =>
      _BookingCompletedPageState();
}

class _BookingCompletedPageState extends ConsumerState<BookingCompletedPage> {
  bool _isPaying = false;
  bool _isPaid = false;
  int _rating = 0;
  bool _isRating = false;
  bool _ratingDone = false;

  Future<void> _handlePay(String bookingId) async {
    setState(() => _isPaying = true);
    try {
      await ref.read(bookingActionsServiceProvider).markAsPaid(bookingId);
      if (!mounted) return;
      setState(() {
        _isPaid = true;
        _isPaying = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paiement confirmé ✅')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isPaying = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur paiement : $e')),
      );
    }
  }

  Future<void> _handleRate(String bookingId, int stars) async {
    setState(() {
      _rating = stars;
      _isRating = true;
    });
    try {
      await ref.read(bookingActionsServiceProvider).rateDriver(
            bookingId: bookingId,
            stars: stars,
          );
      if (!mounted) return;
      setState(() {
        _isRating = false;
        _ratingDone = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Merci pour votre note ⭐')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isRating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur note : $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookingState = ref.watch(bookingProvider);
    final bookingId = bookingState.bookingId;

    final trackingAsync = bookingId != null
        ? ref.watch(bookingTrackingProvider(bookingId))
        : const AsyncValue<BookingTrackingState?>.data(null);
    final tracking = trackingAsync.valueOrNull;

    final estimated = tracking?.estimatedPrice ?? 0.0;
    final waitingCost = tracking?.waitingCost ?? 0.0;
    final waitingMin = tracking?.waitingMinutes ?? 0;
    final finalPrice = tracking?.finalPrice ?? (estimated + waitingCost);

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      appBar: const LuxoraAppBar(
        forceBackButton: false,
        overline: 'TERMINÉE',
        title: 'Course terminée',
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 32),

              // ─── Icône succès ────────────────────────
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: LuxoraColors.champagne.withOpacity(0.1),
                    border: Border.all(
                      color: LuxoraColors.champagne.withOpacity(0.4),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 48,
                    color: LuxoraColors.champagne,
                  ),
                ),
              ),

              const SizedBox(height: 32),

              Text(
                'Course\nterminée.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 32),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 12),

              Text(
                'Merci d\'avoir voyagé avec LUXORA.',
                style: LuxoraTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              // ─── Montant ─────────────────────────────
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
                      'MONTANT TOTAL',
                      style: LuxoraTextStyles.overline.copyWith(
                        fontSize: 9,
                        color: LuxoraColors.textTertiary,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${finalPrice.toStringAsFixed(0)} F',
                      style: LuxoraTextStyles.displayMedium.copyWith(
                        fontSize: 44,
                        color: LuxoraColors.champagne,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (_isPaid)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 14,
                            color: LuxoraColors.success,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Payé',
                            style: LuxoraTextStyles.bodySmall.copyWith(
                              fontSize: 11,
                              color: LuxoraColors.success,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        'En attente de paiement',
                        style: LuxoraTextStyles.bodySmall.copyWith(
                          fontSize: 11,
                          color: LuxoraColors.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: LuxoraSpacing.lg),

              // ─── Bouton Payer ────────────────────────
              if (bookingId != null && !_isPaid)
                LuxoraPrimaryButton(
                  label: _isPaying ? 'Paiement en cours…' : 'Payer maintenant',
                  icon: Icons.payment_rounded,
                  onPressed: _isPaying ? null : () => _handlePay(bookingId),
                ),

              if (_isPaid) ...[
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'Paiement confirmé ✅',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      color: LuxoraColors.success,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: LuxoraSpacing.lg),

              // ─── Détails ─────────────────────────────
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: LuxoraColors.graphite,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    // ─ Prix course ─
                    _DetailRow(
                      label: 'Prix course',
                      value: '${estimated.toStringAsFixed(0)} F',
                    ),

                    // ─ Attente (si applicable) ─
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

                    // ─ Total ─
                    _DetailRow(
                      label: 'Total',
                      value: '${finalPrice.toStringAsFixed(0)} F',
                      valueColor: LuxoraColors.champagne,
                    ),

                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),

                    // ─ Trajet ─
                    _DetailRow(
                      label: 'Trajet',
                      value: tracking?.distanceKm != null
                          ? '${tracking!.distanceKm!.toStringAsFixed(1)} km'
                          : '—',
                    ),

                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),

                    // ─ Durée ─
                    _DetailRow(
                      label: 'Durée',
                      value: tracking?.durationMin != null
                          ? '${tracking!.durationMin} min'
                          : '—',
                    ),

                    const Divider(
                      color: LuxoraColors.divider,
                      height: 24,
                    ),

                    // ─ Date ─
                    _DetailRow(
                      label: 'Date',
                      value: DateFormat('dd MMM yyyy · HH:mm', 'fr').format(
                        tracking?.updatedAt ?? DateTime.now(),
                      ),
                    ),

                    // ─ Chauffeur ─
                    if (tracking?.driverName != null) ...[
                      const Divider(
                        color: LuxoraColors.divider,
                        height: 24,
                      ),
                      _DetailRow(
                        label: 'Chauffeur',
                        value: tracking!.driverName!,
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: LuxoraSpacing.lg),

              // ─── Note chauffeur (si payé) ────────────
              if (_isPaid && bookingId != null && !_ratingDone)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LuxoraColors.graphite,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Notez votre chauffeur',
                        style:
                            LuxoraTextStyles.titleMedium.copyWith(fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Optionnel — vous pouvez passer',
                        style: LuxoraTextStyles.bodySmall.copyWith(
                          fontSize: 11,
                          color: LuxoraColors.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(5, (i) {
                          final star = i + 1;
                          return IconButton(
                            onPressed: _isRating
                                ? null
                                : () => _handleRate(bookingId, star),
                            icon: Icon(
                              star <= _rating
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              size: 32,
                              color: star <= _rating
                                  ? LuxoraColors.champagne
                                  : LuxoraColors.textTertiary,
                            ),
                          );
                        }),
                      ),
                      if (_rating > 0)
                        TextButton(
                          onPressed: () {
                            setState(() => _ratingDone = true);
                          },
                          child: const Text('Passer'),
                        ),
                    ],
                  ),
                ),

              if (_ratingDone) ...[
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'Merci pour votre note ⭐',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      color: LuxoraColors.champagne,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: LuxoraSpacing.xl),

              // ─── Bouton retour ───────────────────────
              LuxoraPrimaryButton(
                label: 'Retour à l\'accueil',
                icon: Icons.home_rounded,
                onPressed: () {
                  ref.read(bookingProvider.notifier).reset();
                  context.go(RouteNames.home);
                },
              ),

              const SizedBox(height: LuxoraSpacing.xxxl),
            ],
          ),
        ),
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
        Text(
          label,
          style: LuxoraTextStyles.bodySmall.copyWith(
            fontSize: 13,
            color: LuxoraColors.textSecondary,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: LuxoraTextStyles.labelLarge.copyWith(
            fontSize: 13,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
