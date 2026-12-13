import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/earning.dart';

class EarningsRepository {
  EarningsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<List<Earning>> watchEarnings(String driverId) {
    return _firestore
        .collection('bookings')
        .where('driverId', isEqualTo: driverId)
        .where('status', isEqualTo: 'completed')
        .limit(50)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(_fromDoc).toList();
      list.sort((a, b) => b.completedAt.compareTo(a.completedAt));
      return list;
    });
  }

  Stream<List<PayoutRequest>> watchPayouts(String driverId) {
    return _firestore
        .collection('drivers')
        .doc(driverId)
        .collection('payouts')
        .orderBy('requestedAt', descending: true)
        .limit(20)
        .snapshots()
        .map((snap) => snap.docs.map(_payoutFromDoc).toList());
  }

  Future<void> requestPayout({
    required String driverId,
    required double amount,
    required String method,
  }) async {
    await _firestore
        .collection('drivers')
        .doc(driverId)
        .collection('payouts')
        .add({
      'amount': amount,
      'method': method,
      'status': 'pending',
      'requestedAt': FieldValue.serverTimestamp(),
    });
  }

  Earning _fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final gross = (data['estimatedPrice'] as num?)?.toDouble() ?? 0;
    final commissionRate =
        (data['commissionRate'] as num?)?.toDouble() ?? 0.15;
    return Earning(
      id: doc.id,
      bookingId: doc.id,
      grossAmount: gross,
      commissionRate: commissionRate,
      netAmount: gross * (1 - commissionRate),
      status: EarningStatus.available,
      completedAt:
          (data['completedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  PayoutRequest _payoutFromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return PayoutRequest(
      id: doc.id,
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      method: data['method'] as String? ?? 'Orange Money',
      status: PayoutStatus.values.firstWhere(
        (s) => s.name == (data['status'] as String?),
        orElse: () => PayoutStatus.pending,
      ),
      requestedAt:
          (data['requestedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
