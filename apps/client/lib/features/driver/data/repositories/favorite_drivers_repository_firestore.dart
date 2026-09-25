import '../../../../core/firebase/firestore_paths.dart';
import '../../../../core/firebase/firestore_service.dart';
import '../../../../core/firebase/models/driver_model.dart';
import '../../domain/entities/driver.dart';
import '../../domain/repositories/favorite_drivers_repository.dart';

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
      final drivers = <Driver>[];

      for (final doc in docs) {
        final driverId = doc['driverId'] as String?;
        if (driverId == null) continue;

        final data = await _firestore
            .getDocument(FirestorePaths.driver(driverId));
        if (data == null) continue;

        drivers.add(
          DriverModel.fromFirestore(driverId, data).copyWith(
            isFavorite: true,
          ),
        );
      }

      // Tri par note décroissante.
      drivers.sort((a, b) => b.rating.compareTo(a.rating));
      return drivers;
    });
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
