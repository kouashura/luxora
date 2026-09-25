import 'package:equatable/equatable.dart';

/// Auteur d'un message.
enum MessageAuthor {
  client,
  concierge,
}

/// Un message de la conversation concierge.
class ConciergeMessage extends Equatable {
  const ConciergeMessage({
    required this.id,
    required this.author,
    required this.content,
    required this.sentAt,
    this.isRead = false,
  });

  final String id;
  final MessageAuthor author;
  final String content;
  final DateTime sentAt;
  final bool isRead;

  ConciergeMessage copyWith({
    String? id,
    MessageAuthor? author,
    String? content,
    DateTime? sentAt,
    bool? isRead,
  }) {
    return ConciergeMessage(
      id: id ?? this.id,
      author: author ?? this.author,
      content: content ?? this.content,
      sentAt: sentAt ?? this.sentAt,
      isRead: isRead ?? this.isRead,
    );
  }

  @override
  List<Object?> get props => [id, author, content, sentAt, isRead];
}

/// Une conversation concierge (1 par utilisateur).
class Conversation extends Equatable {
  const Conversation({
    required this.id,
    required this.userId,
    required this.createdAt,
    this.lastMessageAt,
    this.lastMessagePreview,
    this.unreadCount = 0,
  });

  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime? lastMessageAt;
  final String? lastMessagePreview;
  final int unreadCount;

  @override
  List<Object?> get props => [
        id,
        userId,
        createdAt,
        lastMessageAt,
        lastMessagePreview,
        unreadCount,
      ];
}
