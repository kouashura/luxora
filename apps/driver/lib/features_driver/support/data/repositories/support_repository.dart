import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/support.dart';

class SupportRepository {
  SupportRepository(this._firestore);

  final FirebaseFirestore _firestore;

  /// FAQ statiques.
  List<FaqItem> getFaq() => const [
        FaqItem(
          id: 'wallet',
          category: 'Portefeuille',
          question: 'Comment recharger mon portefeuille ?',
          answer:
              'Allez dans Portefeuille → Recharger. Choisissez un montant '
              'et une méthode (Orange Money, MTN, Moov, Wave ou agent LUXORA). '
              'Votre solde est crédité en quelques secondes.',
        ),
        FaqItem(
          id: 'commission',
          category: 'Portefeuille',
          question: 'Comment est calculée la commission LUXORA ?',
          answer:
              'LUXORA prélève 20 % du prix de chaque course directement sur '
              'votre portefeuille virtuel. Sur une course de 1000 F, 200 F '
              'sont débités et vous encaissez 1000 F en cash.',
        ),
        FaqItem(
          id: 'blocked',
          category: 'Compte',
          question: 'Pourquoi je ne reçois plus de courses ?',
          answer:
              'Votre solde de portefeuille est probablement en dessous du '
              'minimum requis. Rechargez pour réactiver la réception.',
        ),
        FaqItem(
          id: 'kyc',
          category: 'Documents',
          question: 'Combien de temps pour valider mes documents ?',
          answer:
              'Notre équipe vérifie vos documents sous 24h ouvrées. '
              'Vous recevrez une notification dès validation.',
        ),
        FaqItem(
          id: 'cancel',
          category: 'Courses',
          question: 'Puis-je refuser une course ?',
          answer:
              'Oui. Mais un taux de refus élevé peut impacter votre '
              'visibilité sur la plateforme.',
        ),
        FaqItem(
          id: 'client_no_show',
          category: 'Courses',
          question: 'Le client ne s\'est pas présenté, que faire ?',
          answer:
              'Attendez 10 minutes puis contactez le support via le chat. '
              'Un dédommagement pourra être accordé.',
        ),
      ];

  // ─── TICKETS ──────────────────────────────────────

  Stream<List<SupportTicket>> watchTickets(String driverId) {
    return _firestore
        .collection('support_tickets')
        .where('driverId', isEqualTo: driverId)
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .map((snap) => snap.docs.map(_ticketFromDoc).toList());
  }

  Future<String> createTicket({
    required String driverId,
    required String subject,
    required String message,
    required String category,
    TicketPriority priority = TicketPriority.normal,
  }) async {
    final ref =
        await _firestore.collection('support_tickets').add({
      'driverId': driverId,
      'subject': subject,
      'message': message,
      'category': category,
      'status': 'open',
      'priority': priority.name,
      'createdAt': FieldValue.serverTimestamp(),
      'attachments': [],
    });
    return ref.id;
  }

  // ─── CHAT ─────────────────────────────────────────

  Stream<List<Map<String, dynamic>>> watchMessages(String driverId) {
    return _firestore
        .collection('support_chats')
        .doc(driverId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .limit(200)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => {'id': d.id, ...d.data()})
            .toList());
  }

  Future<void> sendMessage({
    required String driverId,
    required String message,
  }) async {
    final chatRef =
        _firestore.collection('support_chats').doc(driverId);

    await chatRef.set({
      'driverId': driverId,
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await chatRef.collection('messages').add({
      'author': 'driver',
      'message': message,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await chatRef.set({
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessage': message,
    }, SetOptions(merge: true));

    // Réponse auto après 2 s
    unawaited(_autoReply(driverId, message));
  }

  Future<void> _autoReply(String driverId, String driverMessage) async {
    await Future<void>.delayed(const Duration(seconds: 2));

    final response = _generateAutoResponse(driverMessage);
    final chatRef =
        _firestore.collection('support_chats').doc(driverId);

    await chatRef.collection('messages').add({
      'author': 'support',
      'message': response,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await chatRef.set({
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessage': response,
    }, SetOptions(merge: true));
  }

  String _generateAutoResponse(String input) {
    final lower = input.toLowerCase();

    if (lower.contains('bonjour') || lower.contains('bonsoir')) {
      return 'Bonsoir 👋 Je suis Aïcha du support LUXORA. '
          'Comment puis-je vous aider ?';
    }
    if (lower.contains('wallet') ||
        lower.contains('solde') ||
        lower.contains('recharge')) {
      return 'Pour recharger votre portefeuille : Portefeuille → '
          'Recharger → choisissez un montant. Le crédit est instantané.';
    }
    if (lower.contains('commission') || lower.contains('20')) {
      return 'La commission LUXORA est de 20 % par course. '
          'Elle est débitée automatiquement de votre portefeuille.';
    }
    if (lower.contains('course') || lower.contains('client')) {
      return 'Pouvez-vous me donner le numéro de la course concernée ? '
          'Je vais vérifier immédiatement.';
    }
    if (lower.contains('document') ||
        lower.contains('kyc') ||
        lower.contains('permis')) {
      return 'Vos documents sont vérifiés sous 24h ouvrées. '
          'Vous recevrez une notification dès validation.';
    }
    if (lower.contains('problème') ||
        lower.contains('bug') ||
        lower.contains('erreur')) {
      return 'Je suis désolé pour ce désagrément. '
          'Pouvez-vous décrire précisément le problème ?';
    }
    if (lower.contains('merci')) {
      return 'Avec plaisir ! N\'hésitez pas si vous avez d\'autres questions 🙏';
    }

    return 'Bien reçu. Un agent va prendre le relais dans quelques instants.';
  }

  // ─── HELPERS ──────────────────────────────────────

  SupportTicket _ticketFromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return SupportTicket(
      id: doc.id,
      driverId: data['driverId'] as String? ?? '',
      subject: data['subject'] as String? ?? '',
      message: data['message'] as String? ?? '',
      status: TicketStatus.values.firstWhere(
        (s) => s.name == (data['status'] as String?),
        orElse: () => TicketStatus.open,
      ),
      priority: TicketPriority.values.firstWhere(
        (p) => p.name == (data['priority'] as String?),
        orElse: () => TicketPriority.normal,
      ),
      createdAt:
          (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      category: data['category'] as String? ?? 'general',
      attachments: (data['attachments'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      resolvedAt: (data['resolvedAt'] as Timestamp?)?.toDate(),
    );
  }
}
