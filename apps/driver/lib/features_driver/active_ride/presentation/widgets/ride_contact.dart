import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../design_system/foundations/colors/luxora_colors.dart';

String? _dialNumber(String? raw) {
  if (raw == null) return null;
  var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.isEmpty) return null;
  if (d.length == 10) d = '225$d';
  if (d.length < 10) return null;
  return '+$d';
}

/// Ouvre le composeur du téléphone avec le numéro de l'interlocuteur.
Future<void> callPhone(BuildContext context, String? raw) async {
  final n = _dialNumber(raw);
  var ok = false;
  if (n != null) {
    try {
      ok = await launchUrl(Uri(scheme: 'tel', path: n));
    } catch (_) {}
  }
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(n == null
          ? 'Numéro indisponible.'
          : "Impossible d'ouvrir le composeur."),
    ));
  }
}

/// Deux boutons : appeler l'interlocuteur et ouvrir le chat de la course.
/// [role] = 'driver' si c'est le chauffeur qui regarde, 'client' sinon.
class RideContactBar extends StatelessWidget {
  const RideContactBar({
    super.key,
    required this.bookingId,
    required this.role,
    this.otherName,
    this.otherPhone,
    this.compact = false,
  });

  final bool compact;
  final String bookingId;
  final String role;
  final String? otherName;
  final String? otherPhone;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: OutlinedButton.icon(
            onPressed: onTap,
            icon: Icon(icon, size: 18),
            label: Text(label),
            style: OutlinedButton.styleFrom(
              foregroundColor: LuxoraColors.champagne,
              side: BorderSide(color: LuxoraColors.champagne),
              padding: EdgeInsets.symmetric(vertical: compact ? 6 : 12),
            ),
          ),
        );
    final title = (otherName != null && otherName!.trim().isNotEmpty)
        ? otherName!
        : (role == 'driver' ? 'Client' : 'Chauffeur');
    return Row(
      children: [
        btn(Icons.call_outlined, 'Appeler', () => callPhone(context, otherPhone)),
        const SizedBox(width: 10),
        btn(
          Icons.chat_bubble_outline_rounded,
          'Message',
          () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => RideChatPage(
              bookingId: bookingId,
              role: role,
              title: title,
            ),
          )),
        ),
      ],
    );
  }
}

/// Chat de la course : bookings/{id}/messages.
class RideChatPage extends StatefulWidget {
  const RideChatPage({
    super.key,
    required this.bookingId,
    required this.role,
    required this.title,
  });

  final String bookingId;
  final String role;
  final String title;

  @override
  State<RideChatPage> createState() => _RideChatPageState();
}

class _RideChatPageState extends State<RideChatPage> {
  final _ctrl = TextEditingController();
  bool _sending = false;

  CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore
      .instance
      .collection('bookings')
      .doc(widget.bookingId)
      .collection('messages');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final raw = _ctrl.text.trim();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (raw.isEmpty || uid == null || _sending) return;
    setState(() => _sending = true);
    try {
      await _col.add({
        'senderId': uid,
        'role': widget.role,
        'text': raw.length > 500 ? raw.substring(0, 500) : raw,
        'createdAt': FieldValue.serverTimestamp(),
      });
      _ctrl.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message non envoyé. Réessayez.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _hour(dynamic ts) {
    if (ts is! Timestamp) return '';
    final d = ts.toDate();
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _col.orderBy('createdAt').limit(200).snapshots(),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return const Center(
                        child: Text('Messagerie indisponible.'));
                  }
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final docs = snap.data!.docs.reversed.toList();
                  if (docs.isEmpty) {
                    return Center(
                      child: Text('Écrivez votre premier message.',
                          style: TextStyle(color: LuxoraColors.textTertiary)),
                    );
                  }
                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: docs.length,
                    itemBuilder: (_, i) {
                      final d = docs[i].data();
                      final mine = d['senderId'] == uid;
                      return Align(
                        alignment:
                            mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.75),
                          decoration: BoxDecoration(
                            color: mine
                                ? LuxoraColors.champagne
                                : LuxoraColors.charcoal,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                (d['text'] ?? '').toString(),
                                style: TextStyle(
                                    color: mine ? Colors.black : Colors.white),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _hour(d['createdAt']),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: mine ? Colors.black54 : Colors.white54,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 500,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Votre message',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _sending ? null : _send,
                    icon: Icon(Icons.send_rounded,
                        color: LuxoraColors.champagne),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
