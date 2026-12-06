import 'dart:async';

import '../../domain/entities/driver.dart';
import '../../domain/repositories/favorite_drivers_repository.dart';
import 'driver_repository.dart';

/// Implémentation locale des favoris (fallback offline).
class FavoriteDriversRepositoryMock implements FavoriteDriversRepository {
  FavoriteDriversRepositoryMock({
    List<String>? initialFavoriteIds,
  }) : _favoriteIds = {...?initialFavoriteIds};

  final Set<String> _favoriteIds;
  final _mock = MockDriverRepository();
  final _controller = StreamController<List<Driver>>.broadcast();

  void _emit() {
    final favorites = _mock
        .getAllDrivers()
        .where((d) => _favoriteIds.contains(d.id))
        .map((d) => d.copyWith(isFavorite: true))
        .toList();
    _controller.add(favorites);
  }

  @override
  Stream<List<Driver>> watchFavoriteDrivers() async* {
    yield _mock
        .getAllDrivers()
        .where((d) => _favoriteIds.contains(d.id))
        .map((d) => d.copyWith(isFavorite: true))
        .toList();
    yield* _controller.stream;
  }

  @override
  Future<void> addFavorite(String driverId) async {
    _favoriteIds.add(driverId);
    _emit();
  }

  @override
  Future<void> removeFavorite(String driverId) async {
    _favoriteIds.remove(driverId);
    _emit();
  }

  @override
  Future<bool> isFavorite(String driverId) async =>
      _favoriteIds.contains(driverId);

  Future<void> dispose() async {
    await _controller.close();
  }
}
