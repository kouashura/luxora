import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../data/repositories/membership_repository.dart';
import '../../domain/entities/membership.dart';

final membershipRepositoryProvider = Provider<MembershipRepository>((ref) {
  return MockMembershipRepository();
});

/// Fiche fidélité réelle (loyalty/{uid}), écrite par le serveur seul.
final loyaltyDocProvider = StreamProvider<Map<String, dynamic>?>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null || uid.isEmpty) return Stream.value(null);
  return FirebaseFirestore.instance
      .collection('loyalty')
      .doc(uid)
      .snapshots()
      .map((s) => s.data());
});

/// 30 dernières lignes de l'historique des points.
final loyaltyHistoryProvider = StreamProvider<List<PointsEvent>>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null || uid.isEmpty) return Stream.value(const <PointsEvent>[]);
  return FirebaseFirestore.instance
      .collection('loyalty')
      .doc(uid)
      .collection('history')
      .orderBy('at', descending: true)
      .limit(30)
      .snapshots()
      .map((s) => s.docs.map((d) {
            final m = d.data();
            final at = m['at'];
            final r = (m['reason'] as String?)?.trim() ?? '';
            return PointsEvent(
              label: r.isEmpty ? 'Points' : r[0].toUpperCase() + r.substring(1),
              points: (m['pts'] as num?)?.toInt() ?? 0,
              date: at is Timestamp ? at.toDate() : DateTime.now(),
            );
          }).toList());
});

MembershipTier _tierOf(Object? t) {
  switch (t) {
    case 'gold':
      return MembershipTier.gold;
    case 'black':
      return MembershipTier.black;
    default:
      return MembershipTier.silver;
  }
}

final membershipProvider = Provider<Membership>((ref) {
  final uid = ref.watch(firebaseUidProvider) ?? '';
  final d = ref.watch(loyaltyDocProvider).valueOrNull ?? const <String, dynamic>{};
  return Membership(
    userId: uid,
    tier: _tierOf(d['tier']),
    points: (d['points'] as num?)?.toInt() ?? 0,
    memberSince:
        FirebaseAuth.instance.currentUser?.metadata.creationTime ?? DateTime.now(),
  );
});

final perksProvider = Provider<List<Perk>>((ref) {
  final membership = ref.watch(membershipProvider);
  return ref
      .watch(membershipRepositoryProvider)
      .getPerksForTier(membership.tier);
});

final pointsHistoryProvider = Provider<List<PointsEvent>>((ref) {
  return ref.watch(loyaltyHistoryProvider).valueOrNull ?? const <PointsEvent>[];
});
