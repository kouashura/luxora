import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../features/concierge/domain/entities/message.dart';

/// Modèle Firestore pour un message.
abstract final class MessageModel {
  static ConciergeMessage fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    return ConciergeMessage(
      id: id,
      author: _parseAuthor(data['author'] as String?),
      content: data['content'] as String? ?? '',
      sentAt: _parseDate(data['sentAt']) ?? DateTime.now(),
      isRead: data['isRead'] as bool? ?? false,
    );
  }

  static Map<String, dynamic> toFirestore(ConciergeMessage message) {
    return {
      'author': message.author.name,
      'content': message.content,
      'sentAt': Timestamp.fromDate(message.sentAt),
      'isRead': message.isRead,
    };
  }

  static MessageAuthor _parseAuthor(String? value) {
    return MessageAuthor.values.firstWhere(
      (a) => a.name == value,
      orElse: () => MessageAuthor.client,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}

/// Modèle Firestore pour une conversation.
abstract final class ConversationModel {
  static Conversation fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    return Conversation(
      id: id,
      userId: data['userId'] as String? ?? '',
      createdAt: MessageModel._parseDate(data['createdAt']) ?? DateTime.now(),
      lastMessageAt: MessageModel._parseDate(data['lastMessageAt']),
      lastMessagePreview: data['lastMessagePreview'] as String?,
      unreadCount: (data['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }

  static Map<String, dynamic> toFirestore(Conversation conversation) {
    return {
      'userId': conversation.userId,
      'createdAt': Timestamp.fromDate(conversation.createdAt),
      'lastMessageAt': conversation.lastMessageAt != null
          ? Timestamp.fromDate(conversation.lastMessageAt!)
          : null,
      'lastMessagePreview': conversation.lastMessagePreview,
      'unreadCount': conversation.unreadCount,
    };
  }
}
