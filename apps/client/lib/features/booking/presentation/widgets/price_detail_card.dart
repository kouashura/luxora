import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/pricing_service.dart';
import '../../../../design_system/components/surfaces/luxora_card.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../providers/booking_price_provider.dart';

class PriceDetailCard extends ConsumerWidget {
  const PriceDetailCard({super.key, required this.vehicleId});

  final String vehicleId;

  Widget _row(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: LuxoraTextStyles.bodySmall.copyWith(
                fontSize: 13,
                color: color ?? LuxoraColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: LuxoraTextStyles.labelLarge
                .copyWith(fontSize: 13, color: color),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(bookingQuoteProvider(vehicleId));
    if (q == null) return const SizedBox.shrink();

    final svc = ref.watch(pricingServiceProvider);
    final offer = ref.watch(bookingOfferProvider);
    final range = svc.offerRange(q.total);
    final current = svc.clampOffer(offer ?? q.total, q.total);
    final step = svc.config.roundTo;
    final divisions = ((range.max - range.min) / step).round();
    final m = q.classMultiplier;
    final differs = current != q.total;

    return LuxoraCard(
      goldBorder: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DÉTAIL DU PRIX',
            style: LuxoraTextStyles.overline.copyWith(
              fontSize: 10,
              letterSpacing: 2,
              color: LuxoraColors.champagne,
            ),
          ),
          const SizedBox(height: 8),
          _row('Prise en charge', PricingService.format(q.base * m)),
          _row('Distance', PricingService.format(q.distance * m)),
          _row('Temps de trajet', PricingService.format(q.time * m)),
          if (q.hasSurge)
            _row(
              ref.watch(quoteReasonProvider) ?? 'Forte demande ×${q.surge.toStringAsFixed(2)}',
              'inclus',
              color: LuxoraColors.champagne,
            ),
          if (q.minimumApplied)
            _row('Tarif minimum appliqué', 'inclus'),
          const Divider(color: LuxoraColors.divider, height: 20),
          _row('Prix calculé', PricingService.format(q.total)),
          const SizedBox(height: 12),
          Text(
            'VOTRE OFFRE',
            style: LuxoraTextStyles.overline.copyWith(
              fontSize: 10,
              letterSpacing: 2,
              color: LuxoraColors.champagne,
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              PricingService.format(current),
              style: LuxoraTextStyles.displayMedium.copyWith(
                fontSize: 30,
                color: LuxoraColors.champagne,
              ),
            ),
          ),
          Slider(
            value: current.toDouble(),
            min: range.min.toDouble(),
            max: range.max.toDouble(),
            divisions: divisions < 1 ? null : divisions,
            activeColor: LuxoraColors.champagne,
            onChanged: (v) => ref.read(bookingOfferProvider.notifier).state =
                svc.clampOffer(v.round(), q.total),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(PricingService.format(range.min),
                  style: LuxoraTextStyles.caption),
              Text(PricingService.format(range.max),
                  style: LuxoraTextStyles.caption),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            differs
                ? 'Le chauffeur peut accepter ou refuser votre offre.'
                : 'Ajustez votre offre : −10 % à +30 % du prix calculé.',
            style: LuxoraTextStyles.caption,
          ),
        ],
      ),
    );
  }
}
