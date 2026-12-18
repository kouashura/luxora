import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../../../../core/firebase/firestore_paths.dart';
import '../../../../core/firebase/firestore_service.dart';
import '../../domain/entities/driver.dart';
import '../../domain/repositories/favorite_drivers_repository.dart';

const _favApi = String.fromEnvironment('OTP_API_URL');

/// Implémentation Firestore des chauffeurs favoris.
///
/// Structure :
/// users/{uid}/favorite_drivers/{driverId} = {
///   driverId: 'alexandre',
///   addedAt: Timestamp,
/// }
class FavoriteDriversRepositoryFirestore
    implements FavoriteDriversRepository {
  FavoriteDriversRepositoryFirestore({
    required FirestoreService firestore,
    required String? Function() getUid,
  })  : _firestore = firestore,
        _getUid = getUid;

  final FirestoreService _firestore;
  final String? Function() _getUid;

  String get _uid {
    final uid = _getUid();
    if (uid == null || uid.isEmpty) {
      throw StateError(
        'Utilisateur non connecté : impossible de lire les favoris.',
      );
    }
    return uid;
  }

  @override
  Stream<List<Driver>> watchFavoriteDrivers() {
    final uid = _getUid();
    if (uid == null || uid.isEmpty) {
      return const Stream.empty();
    }

    return _firestore
        .streamCollection(FirestorePaths.userFavoriteDrivers(uid))
        .asyncMap((docs) async {
      if (docs.isEmpty) return <Driver>[];
      final drivers = await _fetchPublic();
      drivers.sort((a, b) => b.rating.compareTo(a.rating));
      return drivers;
    });
  }

  /// Infos publiques des favoris, fournies par le serveur (fiches chauffeurs privées).
  Future<List<Driver>> _fetchPublic() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return <Driver>[];
    final r = await http.get(
      Uri.parse('$_favApi/favorites/drivers'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) {
      throw StateError('Favoris indisponibles (${r.statusCode}).');
    }
    final list = (jsonDecode(r.body) as Map<String, dynamic>)['drivers'] as List? ?? const [];
    return [
      for (final m in list.whereType<Map<String, dynamic>>())
        Driver(
          id: m['id'] as String? ?? '',
          firstName: m['firstName'] as String? ?? '',
          lastName: m['lastName'] as String? ?? '',
          rating: (m['rating'] as num?)?.toDouble() ?? 5.0,
          tripCount: (m['rides'] as num?)?.toInt() ?? 0,
          yearsOfService: (m['years'] as num?)?.toInt() ?? 0,
          vehicleModel: m['vehicle'] as String? ?? '',
          status: m['status'] == 'available'
              ? DriverStatus.available
              : m['status'] == 'onRide'
                  ? DriverStatus.onRide
                  : DriverStatus.offDuty,
          isFavorite: true,
          languages: const ['Français'],
        ),
    ];
  }

  @override
  Future<void> addFavorite(String driverId) async {
    await _firestore.setDocument(
      FirestorePaths.userFavoriteDriver(_uid, driverId),
      {
        'driverId': driverId,
        'addedAt': DateTime.now().toIso8601String(),
      },
    );
  }

  @override
  Future<void> removeFavorite(String driverId) async {
    await _firestore.deleteDocument(
      FirestorePaths.userFavoriteDriver(_uid, driverId),
    );
  }

  @override
  Future<bool> isFavorite(String driverId) async {
    final data = await _firestore.getDocument(
      FirestorePaths.userFavoriteDriver(_uid, driverId),
    );
    return data != null;
  }
}
