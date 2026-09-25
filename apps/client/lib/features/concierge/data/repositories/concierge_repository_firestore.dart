// ignore_for_file: require_trailing_commas
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/firebase/firestore_service.dart';
import '../../../../core/firebase/models/conversation_model.dart';
import '../../domain/entities/message.dart';

/// Repository Concierge — Firestore.
class ConciergeRepositoryFirestore {
  ConciergeRepositoryFirestore(this._firestore);

  final FirestoreService _firestore;

  /// Récupère (ou crée) la conversation d'un utilisateur.
  Future<String> ensureConversation(String userId) async {
    try {
      // Chercher une conversation existante
      final existing = await _firestore.getCollection(
        'conversations',
        queryBuilder: (q) => q.where('userId', isEqualTo: userId).limit(1),
      );

      if (existing.isNotEmpty) {
        final id = existing.first['id'] as String?;
        if (id != null && id.isNotEmpty) return id;
      }

      // Créer une nouvelle conversation
      final conversationId = await _firestore.addDocument(
        'conversations',
        {
          'userId': userId,
          'createdAt': FieldValue.serverTimestamp(),
          'lastMessageAt': null,
          'lastMessagePreview': null,
          'unreadCount': 0,
        },
      );

      // Ajouter le message d'accueil du concierge
      await _firestore.addDocument(
        'conversations/$conversationId/messages',
        {
          'author': MessageAuthor.concierge.name,
          'content':
              'Bonsoir M. Kouassi.\nComment puis-je vous être utile ce soir ?',
          'sentAt': FieldValue.serverTimestamp(),
          'isRead': false,
        },
      );

      return conversationId;
    } catch (e) {
      throw ErrorMapper.toFailure(e);
    }
  }

  /// Stream des messages d'une conversation (temps réel).
  Stream<List<ConciergeMessage>> streamMessages(String conversationId) {
    return _firestore
        .streamCollection(
          'conversations/$conversationId/messages',
          queryBuilder: (q) => q.orderBy('sentAt', descending: false),
          limit: 100,
        )
        .map(
          (list) => list
              .map((data) => MessageModel.fromFirestore(
                    data['id'] as String? ?? '',
                    data,
                  ))
              .toList(),
        );
  }

  /// Envoie un message client.
  Future<void> sendMessage({
    required String conversationId,
    required String content,
  }) async {
    try {
      await _firestore.addDocument(
        'conversations/$conversationId/messages',
        {
          'author': MessageAuthor.client.name,
          'content': content,
          'sentAt': FieldValue.serverTimestamp(),
          'isRead': false,
        },
      );

      // Mettre à jour la conversation
      await _firestore.updateDocument(
        'conversations/$conversationId',
        {
          'lastMessageAt': FieldValue.serverTimestamp(),
          'lastMessagePreview': content,
          'unreadCount': FieldValue.increment(1),
        },
      );

      // Simuler une réponse du concierge (mode démo)
      await _simulateConciergeResponse(conversationId, content);
    } catch (e) {
      throw ErrorMapper.toFailure(e);
    }
  }

  /// Simule une réponse du concierge après 2 secondes.
  Future<void> _simulateConciergeResponse(
    String conversationId,
    String clientMessage,
  ) async {
    await Future<void>.delayed(const Duration(seconds: 2));

    final response = _generateResponse(clientMessage);

    await _firestore.addDocument(
      'conversations/$conversationId/messages',
      {
        'author': MessageAuthor.concierge.name,
        'content': response,
        'sentAt': FieldValue.serverTimestamp(),
        'isRead': false,
      },
    );

    await _firestore.updateDocument(
      'conversations/$conversationId',
      {
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastMessagePreview': response,
      },
    );
  }

  String _generateResponse(String input) {
    final lower = input.toLowerCase();

    if (lower.contains('restaurant') || lower.contains('table')) {
      return 'Très bien. Pour combien de personnes et à quelle heure '
          'souhaitez-vous dîner ?';
    }
    if (lower.contains('fleur') || lower.contains('bouquet')) {
      return 'Excellent choix. Souhaitez-vous un bouquet livré à une '
          'adresse précise ? Je m\'en occupe.';
    }
    if (lower.contains('spectacle') ||
        lower.contains('concert') ||
        lower.contains('théâtre')) {
      return 'Je vérifie les disponibilités. Avez-vous une préférence de '
          'date ou de genre ?';
    }
    if (lower.contains('voiture') || lower.contains('chauffeur')) {
      return 'Je peux réserver un chauffeur immédiatement. Souhaitez-vous '
          'une classe spécifique ?';
    }
    if (lower.contains('merci')) {
      return 'C\'est un plaisir. N\'hésitez pas si vous avez la moindre '
          'demande.';
    }
    if (lower.contains('bonjour') || lower.contains('bonsoir')) {
      return 'Bonsoir. Que puis-je faire pour vous ce soir ?';
    }

    return 'Je prends note. Un instant, je vérifie la disponibilité et je '
        'reviens vers vous dans quelques minutes.';
  }

  /// Marque tous les messages comme lus.
  Future<void> markAllAsRead(String conversationId) async {
    try {
      await _firestore.updateDocument(
        'conversations/$conversationId',
        {'unreadCount': 0},
      );
    } catch (e) {
      throw ErrorMapper.toFailure(e);
    }
  }
}
