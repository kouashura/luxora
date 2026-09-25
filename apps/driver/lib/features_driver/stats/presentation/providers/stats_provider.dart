import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';
import '../../data/repositories/stats_repository.dart';
import '../../domain/entities/driver_stats.dart';

final statsRepositoryProvider = Provider<StatsRepository>((ref) {
  return StatsRepository(ref.watch(firebaseFirestoreDriverProvider));
});

final driverStatsProvider =
    StreamProvider.autoDispose<DriverStats>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(statsRepositoryProvider).watchStats(uid);
});
