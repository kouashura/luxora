import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Instance Firebase Auth.
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

/// Utilisateur Firebase Auth courant (anonyme).
///
/// Utilisé par les repositories Firestore pour filtrer par UID.
final firebaseCurrentUserProvider = Provider<User?>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  return auth.currentUser;
});

/// UID Firebase courant (null si non connecté).
final firebaseUidProvider = Provider<String?>((ref) {
  return ref.watch(firebaseCurrentUserProvider)?.uid;
});

/// Stream de l'UID (pour réactivité).
final firebaseUidStreamProvider = StreamProvider<String?>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  return auth.authStateChanges().map((user) => user?.uid);
});
