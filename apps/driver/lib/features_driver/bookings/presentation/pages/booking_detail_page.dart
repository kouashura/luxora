import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/driver_booking.dart';
import '../providers/bookings_provider.dart';

class BookingDetailPage extends ConsumerWidget {
  const BookingDetailPage({
    super.key,
    required this.bookingId,
  });

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(bookingDetailProvider(bookingId));

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      body: SafeArea(
        child: detailAsync.when(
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
                style: LuxoraTextStyles.bodyMedium.copyWith(
                  color: LuxoraColors.error,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          data: (detail) {
            if (detail == null) {
              return Center(
                child: Text(
                  'Course introuvable.',
                  style: LuxoraTextStyles.bodyMedium,
                ),
              );
            }

            final booking = detail.booking;
            final date = DateFormat('EEEE dd MMMM yyyy · HH:mm', 'fr')
                .format(booking.completedAt);

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),

                  // Header
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 18,
                          color: LuxoraColors.textPrimary,
                        ),
                        onPressed: () => context.pop(),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'DÉTAIL',
                        style: LuxoraTextStyles.overline.copyWith(
                          fontSize: 10,
                          color: LuxoraColors.textTertiary,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Course.',
                    style: LuxoraTextStyles.displayMedium
                        .copyWith(fontSize: 28),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    date,
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      fontSize: 12,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),

                  const SizedBox(height: LuxoraSpacing.lg),

                  // Prix
                  Container(
                    padding: const EdgeInsets.all(20),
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
                          'REVENU NET',
                          style: LuxoraTextStyles.overline.copyWith(
                            fontSize: 9,
                            color: LuxoraColors.textTertiary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '+${booking.netAmount.toStringAsFixed(0)} F',
                          style: LuxoraTextStyles.displayMedium.copyWith(
                            fontSize: 36,
                            color: LuxoraColors.success,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'sur ${booking.grossAmount.toStringAsFixed(0)} F bruts',
                          style: LuxoraTextStyles.bodySmall.copyWith(
                            fontSize: 11,
                            color: LuxoraColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: LuxoraSpacing.lg),

                  // Trajet
                  _Section(
                    title: 'TRAJET',
                    children: [
                      _InfoRow(
                        icon: Icons.my_location_rounded,
                        iconColor: LuxoraColors.success,
                        label: 'Départ',
                        value: booking.pickupAddress,
                      ),
                      const SizedBox(height: 12),
                      _InfoRow(
                        icon: Icons.location_on_rounded,
                        iconColor: LuxoraColors.error,
                        label: 'Arrivée',
                        value: booking.destinationAddress,
                      ),
                      if (booking.distanceKm != null) ...[
                        const SizedBox(height: 12),
                        _InfoRow(
                          icon: Icons.straighten_rounded,
                          iconColor: LuxoraColors.champagne,
                          label: 'Distance',
                          value:
                              '${booking.distanceKm!.toStringAsFixed(1)} km',
                        ),
                      ],
                      if (booking.durationMin != null) ...[
                        const SizedBox(height: 12),
                        _InfoRow(
                          icon: Icons.schedule_rounded,
                          iconColor: LuxoraColors.champagne,
                          label: 'Durée',
                          value: '${booking.durationMin} min',
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: LuxoraSpacing.lg),

                  // Client
                  _Section(
                    title: 'CLIENT',
                    children: [
                      _InfoRow(
                        icon: Icons.person_rounded,
                        iconColor: LuxoraColors.champagne,
                        label: 'Nom',
                        value: booking.clientName,
                      ),
                      if (detail.clientRating != null) ...[
                        const SizedBox(height: 12),
                        _InfoRow(
                          icon: Icons.star_rounded,
                          iconColor: LuxoraColors.champagne,
                          label: 'Note donnée',
                          value:
                              '${detail.clientRating!.toStringAsFixed(1)} / 5',
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: LuxoraSpacing.lg),

                  // Paiement
                  _Section(
                    title: 'PAIEMENT',
                    children: [
                      _InfoRow(
                        icon: Icons.credit_card_rounded,
                        iconColor: LuxoraColors.champagne,
                        label: 'Méthode',
                        value: detail.paymentMethod ?? 'Carte',
                      ),
                      const SizedBox(height: 12),
                      _InfoRow(
                        icon: Icons.receipt_long_rounded,
                        iconColor: LuxoraColors.champagne,
                        label: 'Commission',
                        value: '${booking.commission.toStringAsFixed(0)} F',
                      ),
                    ],
                  ),

                  const SizedBox(height: LuxoraSpacing.xl),

                  // Actions
                  if (detail.clientRating == null)
                    LuxoraPrimaryButton(
                      label: 'Noter le client',
                      icon: Icons.star_outline_rounded,
                      onPressed: () =>
                          _showRatingDialog(context, ref, bookingId),
                    ),

                  if (detail.clientRating == null) const SizedBox(height: 12),

                  OutlinedButton.icon(
                    onPressed: () => _shareInvoice(context, booking),
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text('Partager la facture'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: LuxoraColors.divider),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      foregroundColor: LuxoraColors.textSecondary,
                    ),
                  ),

                  const SizedBox(height: 12),

                  if (!detail.incidentReported)
                    TextButton.icon(
                      onPressed: () =>
                          _showIncidentDialog(context, ref, bookingId),
                      icon: const Icon(
                        Icons.report_problem_outlined,
                        size: 16,
                        color: LuxoraColors.error,
                      ),
                      label: const Text(
                        'Signaler un incident',
                        style: TextStyle(color: LuxoraColors.error),
                      ),
                    ),

                  const SizedBox(height: LuxoraSpacing.xxxl),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _shareInvoice(
    BuildContext context,
    DriverBooking booking,
  ) async {
    final text = '''
LUXORA — Facture
Course : ${booking.id}
Date : ${DateFormat('dd/MM/yyyy HH:mm', 'fr').format(booking.completedAt)}
Trajet : ${booking.pickupAddress} → ${booking.destinationAddress}
Net : ${booking.netAmount.toStringAsFixed(0)} F
''';

    final uri = Uri(
      scheme: 'sms',
      path: '',
      queryParameters: {'body': text},
    );

    try {
      await launchUrl(uri);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Partage non disponible.')),
        );
      }
    }
  }

  Future<void> _showRatingDialog(
    BuildContext context,
    WidgetRef ref,
    String bookingId,
  ) async {
    double rating = 5.0;
    final commentController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: LuxoraColors.graphite,
          title: const Text('Noter le client'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  return IconButton(
                    icon: Icon(
                      i < rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: LuxoraColors.champagne,
                    ),
                    onPressed: () =>
                        setDialogState(() => rating = i + 1.0),
                  );
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: commentController,
                maxLines: 2,
                style: const TextStyle(color: LuxoraColors.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'Commentaire (optionnel)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Valider'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      await ref.read(bookingActionProvider.notifier).rateClient(
            bookingId: bookingId,
            rating: rating,
            comment: commentController.text.trim().isEmpty
                ? null
                : commentController.text.trim(),
          );
    }
  }

  Future<void> _showIncidentDialog(
    BuildContext context,
    WidgetRef ref,
    String bookingId,
  ) async {
    String? reason;
    final detailsController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: LuxoraColors.graphite,
          title: const Text('Signaler un incident'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final r in [
                'Client irrespectueux',
                'Adresse incorrecte',
                'Paiement non reçu',
                'Problème de véhicule',
                'Autre',
              ])
                RadioListTile<String>(
                  value: r,
                  groupValue: reason,
                  onChanged: (v) => setDialogState(() => reason = v),
                  title: Text(r),
                  activeColor: LuxoraColors.champagne,
                  contentPadding: EdgeInsets.zero,
                ),
              TextField(
                controller: detailsController,
                maxLines: 2,
                style: const TextStyle(color: LuxoraColors.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'Détails (optionnel)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, reason != null),
              child: const Text('Signaler'),
            ),
          ],
        ),
      ),
    );

    if (result == true && reason != null) {
      await ref.read(bookingActionProvider.notifier).reportIncident(
            bookingId: bookingId,
            reason: reason!,
            details: detailsController.text.trim().isEmpty
                ? null
                : detailsController.text.trim(),
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Incident signalé.')),
        );
      }
    }
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: LuxoraTextStyles.overline.copyWith(
            fontSize: 9,
            color: LuxoraColors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: LuxoraColors.graphite,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: LuxoraTextStyles.caption.copyWith(
                  fontSize: 9,
                  color: LuxoraColors.textTertiary,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: LuxoraTextStyles.bodySmall.copyWith(
                  fontSize: 13,
                  color: LuxoraColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
