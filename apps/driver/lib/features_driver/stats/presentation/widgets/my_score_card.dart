import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';

/// Carte « Mon score » : niveau, points sur 30 jours, note moyenne, commission.
/// Données : driverScores/{uid}, calculées par le serveur.
class MyScoreCard extends StatelessWidget {
  const MyScoreCard({super.key});

  // (id, nom, points 30 j, note minimale, commission %)
  static const _levels = <(String, String, int, double, int)>[
    ('bronze', 'Bronze', 0, 0.0, 15),
    ('argent', 'Argent', 300, 4.6, 14),
    ('or', 'Or', 700, 4.75, 13),
    ('platine', 'Platine', 1200, 4.85, 12),
  ];

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('driverScores')
          .doc(uid)
          .snapshots(),
      builder: (context, snap) {
        final d = snap.data?.data() ?? const <String, dynamic>{};
        var idx = _levels.indexWhere((l) => l.$1 == (d['level'] ?? 'bronze'));
        if (idx < 0) idx = 0;
        final lv = _levels[idx];
        final next = idx < _levels.length - 1 ? _levels[idx + 1] : null;
        final pts = (d['points30'] as num?)?.toInt() ?? 0;
        final avg = (d['ratingAvg'] as num?)?.toDouble();
        final rides = (d['rides'] as num?)?.toInt() ?? 0;
        final warning = d['warning'] as String?;
        final progress = next == null ? 1.0 : (pts / next.$3).clamp(0.0, 1.0);

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: LuxoraColors.graphite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LuxoraColors.champagne.withOpacity(0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.military_tech_rounded,
                      color: LuxoraColors.champagne, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    'MON SCORE',
                    style: LuxoraTextStyles.overline.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Niveau ${lv.$2}',
                    style: LuxoraTextStyles.labelLarge.copyWith(
                      color: LuxoraColors.champagne,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _Metric(label: 'Points (30 j)', value: '$pts'),
                  _Metric(
                    label: 'Note moyenne',
                    value: avg == null ? '-' : avg.toStringAsFixed(2),
                  ),
                  _Metric(label: 'Commission', value: '${lv.$5} %'),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: Colors.white12,
                  color: LuxoraColors.champagne,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                next == null
                    ? 'Niveau maximum. Les 10 meilleurs Platine du mois (60 courses minimum) reçoivent un bonus.'
                    : 'Prochain niveau ${next.$2} : ${next.$3} points sur 30 jours et une note '
                        'd\'au moins ${next.$4} (commission ${next.$5} %).',
                style: LuxoraTextStyles.bodySmall.copyWith(
                  fontSize: 12,
                  color: LuxoraColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '+10 par course, +3 si vous arrivez à l\'heure, +5 pour une note de 5/5. '
                'Annuler une course acceptée : -20. Offres ignorées : -5 toutes les 3.',
                style: LuxoraTextStyles.bodySmall.copyWith(
                  fontSize: 11,
                  color: LuxoraColors.textTertiary,
                ),
              ),
              if (rides == 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Votre score démarre à votre première course terminée.',
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    fontSize: 11,
                    color: LuxoraColors.textTertiary,
                  ),
                ),
              ],
              if (warning != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: LuxoraColors.error.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    warning == 'revue'
                        ? 'Votre note est trop basse : votre compte va être examiné par l\'équipe.'
                        : 'Attention : votre note moyenne baisse. Soignez l\'accueil et la conduite.',
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      fontSize: 12,
                      color: LuxoraColors.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: LuxoraTextStyles.bodySmall.copyWith(
              fontSize: 11,
              color: LuxoraColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
