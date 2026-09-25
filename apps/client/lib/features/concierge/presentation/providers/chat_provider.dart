import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/providers/observability_providers.dart';

import '../../../../core/firebase/providers/current_user_provider.dart';
import '../../../../core/firebase/providers/firestore_providers.dart';
import '../../data/repositories/concierge_repository_firestore.dart';
import '../../domain/entities/message.dart';

// ─── Repository Firestore ────────────────────────────────
final conciergeRepositoryProvider =
    Provider<ConciergeRepositoryFirestore>((ref) {
  return ConciergeRepositoryFirestore(
    ref.watch(firestoreServiceProvider),
  );
});

// ─── Conversation ID ─────────────────────────────────────
final conversationIdProvider = FutureProvider.autoDispose<String?>((ref) async {
  final uid = ref.watch(firebaseUidProvider);
  if (uid == null) return null;
  return ref.watch(conciergeRepositoryProvider).ensureConversation(uid);
});

// ─── Stream des messages (temps réel Firestore) ──────────
final messagesProvider =
    StreamProvider.autoDispose<List<ConciergeMessage>>((ref) {
  final conversationAsync = ref.watch(conversationIdProvider);
  return conversationAsync.maybeWhen(
    data: (conversationId) {
      if (conversationId == null || conversationId.isEmpty) {
        return const Stream.empty();
      }
      return ref
          .watch(conciergeRepositoryProvider)
          .streamMessages(conversationId);
    },
    orElse: () => const Stream.empty(),
  );
});

// ─── Envoi de message ────────────────────────────────────
final sendMessageProvider = Provider<Future<void> Function(String)>((ref) {
  return (content) async {
    if (content.trim().isEmpty) return;

    final conversationId = await ref.read(conversationIdProvider.future);
    if (conversationId == null) return;

    await ref.read(conciergeRepositoryProvider).sendMessage(
          conversationId: conversationId,
          content: content.trim(),
        );

    await ref.read(analyticsServiceProvider).logConciergeMessageSent();
  };
});
