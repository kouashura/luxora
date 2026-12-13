import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/wallet.dart';

class WalletRepository {
  WalletRepository(this._firestore);

  final FirebaseFirestore _firestore;

  /// Stream du wallet.
  Stream<Wallet?> watchWallet(String driverId) {
    return _firestore
        .collection('drivers')
        .doc(driverId)
        .snapshots()
        .asyncMap((snap) async {
      if (!snap.exists) return null;
      final data = snap.data() ?? {};

      // Récupère les totaux
      final earnings = await _firestore
          .collection('bookings')
          .where('driverId', isEqualTo: driverId)
          .where('status', isEqualTo: 'completed')
          .limit(500)
          .get();

      double totalEarnings = 0;
      double totalCommission = 0;
      for (final doc in earnings.docs) {
        final d = doc.data();
        final price = (d['estimatedPrice'] as num?)?.toDouble() ?? 0;
        final rate = (d['commissionRate'] as num?)?.toDouble() ?? 0.15;
        totalEarnings += price;
        totalCommission += price * rate;
      }

      final recharges = await _firestore
          .collection('drivers')
          .doc(driverId)
          .collection('walletTransactions')
          .where('type', isEqualTo: 'credit')
          .where('source', whereIn: [
            'orangeMoney',
            'mtnMoney',
            'moovMoney',
            'wave',
            'agent',
          ])
          .limit(500)
          .get();

      double totalRecharges = 0;
      for (final doc in recharges.docs) {
        totalRecharges +=
            (doc.data()['amount'] as num?)?.toDouble() ?? 0;
      }

      return Wallet(
        balance: (data['walletBalance'] as num?)?.toDouble() ?? 0,
        minBalance: (data['walletMinBalance'] as num?)?.toDouble() ?? 1000,
        totalEarnings: totalEarnings,
        totalCommission: totalCommission,
        totalRecharges: totalRecharges,
        lastUpdate:
            (data['lastWalletUpdate'] as Timestamp?)?.toDate(),
      );
    });
  }

  /// Stream des transactions.
  Stream<List<WalletTransaction>> watchTransactions(String driverId) {
    return _firestore
        .collection('drivers')
        .doc(driverId)
        .collection('walletTransactions')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  /// Crédit — recharge.
  Future<void> credit({
    required String driverId,
    required double amount,
    required WalletTxSource source,
    required String description,
  }) async {
    final ref =
        _firestore.collection('drivers').doc(driverId);

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw StateError('Chauffeur introuvable.');

      final current =
          (snap.data()?['walletBalance'] as num?)?.toDouble() ?? 0;
      final newBalance = current + amount;

      tx.update(ref, {
        'walletBalance': newBalance,
        'lastWalletUpdate': FieldValue.serverTimestamp(),
      });

      tx.set(
        ref.collection('walletTransactions').doc(),
        {
          'type': 'credit',
          'amount': amount,
          'source': source.name,
          'description': description,
          'balanceAfter': newBalance,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    });
  }

  /// Débit — commission.
  Future<void> debitCommission({
    required String driverId,
    required double amount,
    required String bookingId,
  }) async {
    final ref = _firestore.collection('drivers').doc(driverId);

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw StateError('Chauffeur introuvable.');

      final current =
          (snap.data()?['walletBalance'] as num?)?.toDouble() ?? 0;
      final newBalance = current - amount;

      tx.update(ref, {
        'walletBalance': newBalance,
        'lastWalletUpdate': FieldValue.serverTimestamp(),
      });

      tx.set(
        ref.collection('walletTransactions').doc(),
        {
          'type': 'debit',
          'amount': amount,
          'source': 'commission',
          'description': 'Commission LUXORA',
          'balanceAfter': newBalance,
          'bookingId': bookingId,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
    });
  }

  WalletTransaction _fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return WalletTransaction(
      id: doc.id,
      type: WalletTxType.values.firstWhere(
        (t) => t.name == (data['type'] as String?),
        orElse: () => WalletTxType.credit,
      ),
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      source: WalletTxSource.values.firstWhere(
        (s) => s.name == (data['source'] as String?),
        orElse: () => WalletTxSource.adjustment,
      ),
      description: data['description'] as String? ?? '',
      balanceAfter: (data['balanceAfter'] as num?)?.toDouble() ?? 0,
      createdAt:
          (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      bookingId: data['bookingId'] as String?,
    );
  }
}
