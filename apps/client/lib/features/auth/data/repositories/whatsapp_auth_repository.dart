import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/firebase/firebase_auth_service.dart';
import '../../domain/entities/user_entity.dart';
import '../datasources/otp_api.dart';
import 'auth_repository_impl.dart';

/// Connexion par code WhatsApp : le serveur vérifie le code et renvoie
/// un jeton Firebase, avec lequel l'app se connecte.
class WhatsappAuthRepository extends AuthRepositoryImpl {
  WhatsappAuthRepository({
    required FirebaseAuthService authService,
    required FirebaseFirestore firestore,
    OtpApi? api,
  })  : _auth = authService,
        _db = firestore,
        _api = api ?? OtpApi(),
        super(authService: authService, firestore: firestore);

  final FirebaseAuthService _auth;
  final FirebaseFirestore _db;
  final OtpApi _api;

  @override
  Future<String> sendOtp({required String phoneNumber}) async {
    final phone = phoneNumber.contains('@')
        ? phoneNumber.trim().toLowerCase()
        : phoneNumber.replaceAll(RegExp(r'[\s\-().]'), '');
    await _api.requestCode(phone);
    // Le numéro normalisé sert d'identifiant de vérification.
    return phone;
  }

  @override
  Future<UserEntity> verifyOtp({
    required String verificationId,
    required String code,
  }) async {
    final token = await _api.verifyCode(verificationId, code);
    final cred = await _auth.instance.signInWithCustomToken(token);
    final user = cred.user!;

    final ref = _db.collection('users').doc(user.uid);
    final exists = (await ref.get()).exists;
    await ref.set(
      {
        'uid': user.uid,
        if (verificationId.contains('@'))
          'email': verificationId
        else
          'phoneNumber': user.phoneNumber ?? verificationId,
        if (!exists) 'createdAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );

    return currentUser!;
  }
}
