import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/payout_method.dart';

class PayoutMethodsRepository {
  PayoutMethodsRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<PayoutMethod?> watchMethod(String driverId) {
    return _firestore
        .collection('drivers')
        .doc(driverId)
        .snapshots()
        .map((snap) {
      if (!snap.exists) return null;
      final data = snap.data() ?? {};
      final methodStr = data['payoutMethod'] as String?;
      final phone = data['payoutPhone'] as String?;
      if (methodStr == null || phone == null) return null;

      final op = PayoutOperator.values.firstWhere(
        (o) => o.name == methodStr,
        orElse: () => PayoutOperator.orangeMoney,
      );
      return PayoutMethod(operator: op, phoneNumber: phone);
    });
  }

  Future<void> saveMethod({
    required String driverId,
    required PayoutMethod method,
  }) async {
    await _firestore.collection('drivers').doc(driverId).set(
      {
        'payoutMethod': method.operator.name,
        'payoutPhone': method.phoneNumber,
        'payoutUpdatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }
}
