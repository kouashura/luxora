import 'package:equatable/equatable.dart';

enum TicketStatus {
  open('Ouvert'),
  inProgress('En cours'),
  resolved('Résolu'),
  closed('Fermé');

  const TicketStatus(this.label);
  final String label;
}

enum TicketPriority {
  low('Faible'),
  normal('Normale'),
  high('Haute'),
  urgent('Urgente');

  const TicketPriority(this.label);
  final String label;
}

class FaqItem extends Equatable {
  const FaqItem({
    required this.id,
    required this.question,
    required this.answer,
    this.category = 'Général',
  });

  final String id;
  final String question;
  final String answer;
  final String category;

  @override
  List<Object?> get props => [id];
}

class SupportTicket extends Equatable {
  const SupportTicket({
    required this.id,
    required this.driverId,
    required this.subject,
    required this.message,
    required this.status,
    required this.priority,
    required this.createdAt,
    this.category = 'general',
    this.attachments = const [],
    this.resolvedAt,
  });

  final String id;
  final String driverId;
  final String subject;
  final String message;
  final TicketStatus status;
  final TicketPriority priority;
  final DateTime createdAt;
  final String category;
  final List<String> attachments;
  final DateTime? resolvedAt;

  @override
  List<Object?> get props => [id, status];
}
