import 'package:flutter/material.dart';

import '../../domain/entities/membership.dart';

/// Repository membership.
/// Les avantages sont ceux du programme Luxora validé (points, niveaux).
/// Le solde et l'historique réels viennent de loyalty/{uid} (voir membership_provider).
abstract class MembershipRepository {
  Membership getMembership(String userId);
  List<Perk> getPerksForTier(MembershipTier tier);
  List<PointsEvent> getPointsHistory(String userId);
}

class MockMembershipRepository implements MembershipRepository {
  @override
  Membership getMembership(String userId) {
    return Membership(
      userId: userId,
      tier: MembershipTier.silver,
      points: 0,
      memberSince: DateTime.now(),
    );
  }

  static const _base = [
    Perk(
      title: '1 point pour 100 F',
      description: 'Sur chaque course payée (péages exclus).',
      icon: Icons.stars_rounded,
    ),
    Perk(
      title: 'Bon de 2 500 F',
      description: 'Échangez 500 points contre une réduction (bientôt).',
      icon: Icons.card_giftcard_rounded,
    ),
    Perk(
      title: 'Bonus de bienvenue',
      description: '+100 points sur votre première course.',
      icon: Icons.celebration_outlined,
    ),
    Perk(
      title: 'Votre avis compte',
      description: '+5 points si vous notez la course dans les 24 h.',
      icon: Icons.rate_review_outlined,
    ),
  ];

  @override
  List<Perk> getPerksForTier(MembershipTier tier) {
    switch (tier) {
      case MembershipTier.silver:
        return _base;
      case MembershipTier.gold:
        return const [
          Perk(
            title: 'Points x1,25',
            description: 'Chaque course rapporte 25 % de points en plus.',
            icon: Icons.trending_up_rounded,
          ),
          Perk(
            title: '5 minutes d\'attente offertes',
            description: 'Au lieu de 3 minutes pour les autres membres.',
            icon: Icons.timer_outlined,
          ),
          Perk(
            title: 'Chauffeurs Or et Platine',
            description: 'Proposés en priorité quand ils sont à moins de 10 min.',
            icon: Icons.workspace_premium_rounded,
          ),
          ..._base,
        ];
      case MembershipTier.black:
        return const [
          Perk(
            title: 'Points x1,5',
            description: 'Chaque course rapporte 50 % de points en plus.',
            icon: Icons.trending_up_rounded,
          ),
          Perk(
            title: 'Chauffeurs Platine en priorité',
            description: 'Les meilleurs chauffeurs Luxora, à moins de 10 min.',
            icon: Icons.diamond_outlined,
          ),
          Perk(
            title: '5 minutes d\'attente offertes',
            description: 'Au lieu de 3 minutes pour les membres Silver.',
            icon: Icons.timer_outlined,
          ),
          ..._base,
        ];
    }
  }

  @override
  List<PointsEvent> getPointsHistory(String userId) => const [];
}
