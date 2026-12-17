import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

String? _cleanPhone(String raw) {
  var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.length == 13 && d.startsWith('225')) d = d.substring(3);
  return d.length == 10 ? '+225$d' : null;
}

/// Vérifie que le client a un numéro de contact (demandé une seule fois).
Future<bool> ensureClientContact(BuildContext context) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return false;
  final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
  try {
    final m = (await ref.get()).data() ?? {};
    if (_cleanPhone((m['contactPhone'] ?? '').toString()) != null) return true;
  } catch (_) {}
  if (!context.mounted) return false;
  final phone = await _askPhone(context);
  if (phone == null) return false;
  try {
    await ref.set({'contactPhone': phone}, SetOptions(merge: true));
    return true;
  } catch (_) {
    return false;
  }
}

Future<String?> _askPhone(BuildContext context) {
  final ctrl = TextEditingController();
  String? err;
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: const Text('Votre numéro de téléphone'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Votre chauffeur pourra vous appeler pendant la course.'),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(hintText: '07 00 00 00 00', errorText: err),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () {
              final p = _cleanPhone(ctrl.text);
              if (p == null) {
                setS(() => err = 'Numéro à 10 chiffres requis');
                return;
              }
              Navigator.of(ctx).pop(p);
            },
            child: const Text('Valider'),
          ),
        ],
      ),
    ),
  );
}

/// Demande et enregistre un nouveau numéro (modification depuis le profil).
Future<bool> editClientContact(BuildContext context) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return false;
  final phone = await _askPhone(context);
  if (phone == null) return false;
  try {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .set({'contactPhone': phone}, SetOptions(merge: true));
    return true;
  } catch (_) {
    return false;
  }
}
