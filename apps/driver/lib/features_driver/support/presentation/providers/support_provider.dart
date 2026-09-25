import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/services/providers/driver_location_providers.dart';
import '../../data/repositories/support_repository.dart';
import '../../domain/entities/support.dart';

final supportRepositoryProvider = Provider<SupportRepository>((ref) {
  return SupportRepository(ref.watch(firebaseFirestoreDriverProvider));
});

final faqProvider = Provider<List<FaqItem>>((ref) {
  return ref.watch(supportRepositoryProvider).getFaq();
});

final ticketsProvider =
    StreamProvider.autoDispose<List<SupportTicket>>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(supportRepositoryProvider).watchTickets(uid);
});

final supportMessagesProvider =
    StreamProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return const Stream.empty();
  return ref.watch(supportRepositoryProvider).watchMessages(uid);
});

@immutable
class SupportActionState {
  const SupportActionState({this.isLoading = false, this.error});

  final bool isLoading;
  final String? error;
}

class SupportActionNotifier extends StateNotifier<SupportActionState> {
  SupportActionNotifier(this._ref) : super(const SupportActionState());

  final Ref _ref;

  Future<String?> createTicket({
    required String subject,
    required String message,
    required String category,
    TicketPriority priority = TicketPriority.normal,
  }) async {
    final uid = _ref.read(firebaseUidProvider);
    if (uid == null) {
      state = const SupportActionState(error: 'Non connecté.');
      return null;
    }
    state = const SupportActionState(isLoading: true);
    try {
      final id = await _ref.read(supportRepositoryProvider).createTicket(
            driverId: uid,
            subject: subject,
            message: message,
            category: category,
            priority: priority,
          );
      state = const SupportActionState();
      return id;
    } catch (e) {
      state = SupportActionState(error: e.toString());
      return null;
    }
  }

  Future<bool> sendMessage(String message) async {
    final uid = _ref.read(firebaseUidProvider);
    if (uid == null) return false;
    try {
      await _ref.read(supportRepositoryProvider).sendMessage(
            driverId: uid,
            message: message,
          );
      return true;
    } catch (e) {
      state = SupportActionState(error: e.toString());
      return false;
    }
  }
}

final supportActionProvider =
    StateNotifierProvider<SupportActionNotifier, SupportActionState>((ref) {
  return SupportActionNotifier(ref);
});
