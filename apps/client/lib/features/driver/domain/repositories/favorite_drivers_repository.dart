import '../entities/driver.dart';

/// Contrat du repository des chauffeurs favoris.
abstract class FavoriteDriversRepository {
  /// Stream temps réel des chauffeurs favoris de l'utilisateur.
  Stream<List<Driver>> watchFavoriteDrivers();

  /// Ajoute un chauffeur aux favoris.
  Future<void> addFavorite(String driverId);

  /// Retire un chauffeur des favoris.
  Future<void> removeFavorite(String driverId);

  /// Vérifie si un chauffeur est en favori.
  Future<bool> isFavorite(String driverId);
}
