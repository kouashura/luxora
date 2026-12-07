import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';

class Offer {
  const Offer({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.partner,
    required this.order,
    this.route,
    this.url,
  });

  final String id;
  final String title;
  final String subtitle;
  final bool partner;
  final int order;
  final String? route;
  final String? url;
}

final offersProvider = StreamProvider.autoDispose<List<Offer>>((ref) {
  return FirebaseFirestore.instance
      .collection('offers')
      .limit(20)
      .snapshots()
      .map((snap) {
    final now = DateTime.now();
    final list = <Offer>[];
    for (final d in snap.docs) {
      final m = d.data();
      if (m['active'] == false) continue;
      final starts = (m['startsAt'] as Timestamp?)?.toDate();
      final ends = (m['endsAt'] as Timestamp?)?.toDate();
      if (starts != null && now.isBefore(starts)) continue;
      if (ends != null && now.isAfter(ends)) continue;
      final title = (m['title'] ?? '').toString().trim();
      if (title.isEmpty) continue;
      list.add(Offer(
        id: d.id,
        title: title,
        subtitle: (m['subtitle'] ?? '').toString(),
        partner: m['partner'] == true,
        order: (m['order'] as num?)?.toInt() ?? 100,
        route: (m['route'] as String?)?.trim(),
        url: (m['url'] as String?)?.trim(),
      ));
    }
    list.sort((a, b) => a.order.compareTo(b.order));
    return list;
  });
});

/// Offres masquees pendant la session (pas de stockage local pour l'instant).
final hiddenOffersProvider = StateProvider<Set<String>>((ref) => {});

class OffersSection extends ConsumerWidget {
  const OffersSection({super.key});

  Future<void> _open(BuildContext context, Offer o) async {
    final route = o.route ?? '';
    final url = o.url ?? '';
    if (route.startsWith('/')) {
      context.push(route);
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri != null && uri.scheme == 'https') {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(offersProvider).valueOrNull ?? const <Offer>[];
    final hidden = ref.watch(hiddenOffersProvider);
    final offers =
        all.where((o) => !hidden.contains(o.id)).take(3).toList();
    if (offers.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'SÉLECTION LUXORA',
          style: LuxoraTextStyles.overline.copyWith(
            fontSize: 10,
            letterSpacing: 2.4,
            color: LuxoraColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        for (final o in offers) ...[
          GestureDetector(
            onTap: () => _open(context, o),
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
              decoration: BoxDecoration(
                color: LuxoraColors.charcoal,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: LuxoraColors.champagne.withOpacity(0.3),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: LuxoraColors.graphite,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.workspace_premium_outlined,
                      size: 20,
                      color: LuxoraColors.champagne,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          o.partner ? 'PARTENAIRE' : 'LUXORA',
                          style: LuxoraTextStyles.caption.copyWith(
                            fontSize: 9,
                            letterSpacing: 1.6,
                            color: LuxoraColors.champagne,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          o.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: LuxoraTextStyles.labelLarge
                              .copyWith(fontSize: 14),
                        ),
                        if (o.subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            o.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: LuxoraTextStyles.bodySmall
                                .copyWith(fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Masquer',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: LuxoraColors.textTertiary,
                    ),
                    onPressed: () => ref
                        .read(hiddenOffersProvider.notifier)
                        .state = {...hidden, o.id},
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 22),
      ],
    );
  }
}
