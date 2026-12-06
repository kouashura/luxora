import 'package:flutter_test/flutter_test.dart';
import 'package:luxora_driver/features_driver/support/domain/entities/support.dart';

void main() {
  group('SupportTicket', () {
    test('création correcte', () {
      final ticket = SupportTicket(
        id: 't1',
        driverId: 'd1',
        subject: 'Problème',
        message: 'Description',
        status: TicketStatus.open,
        priority: TicketPriority.high,
        createdAt: DateTime.now(),
      );
      expect(ticket.status, TicketStatus.open);
      expect(ticket.priority, TicketPriority.high);
    });
  });

  group('TicketStatus', () {
    test('labels sont corrects', () {
      expect(TicketStatus.open.label, 'Ouvert');
      expect(TicketStatus.inProgress.label, 'En cours');
      expect(TicketStatus.resolved.label, 'Résolu');
      expect(TicketStatus.closed.label, 'Fermé');
    });
  });

  group('TicketPriority', () {
    test('4 priorités existent', () {
      expect(TicketPriority.values.length, 4);
    });
  });

  group('FaqItem', () {
    test('création correcte', () {
      const item = FaqItem(
        id: 'faq1',
        question: 'Comment recharger ?',
        answer: 'Allez dans Portefeuille.',
      );
      expect(item.id, 'faq1');
      expect(item.category, 'Général');
    });
  });
}
