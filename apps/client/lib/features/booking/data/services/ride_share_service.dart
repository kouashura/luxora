import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

const _api = String.fromEnvironment('OTP_API_URL');

/// Crée un lien de suivi puis ouvre WhatsApp avec le message prêt à envoyer.
Future<void> shareRide(BuildContext context, String bookingId) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Session expirée : reconnectez-vous.')));
      return;
    }
    messenger.showSnackBar(const SnackBar(
        content: Text('Préparation du lien…'),
        duration: Duration(seconds: 2)));
    final r = await http
        .post(
          Uri.parse('$_api/rides/share'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'bookingId': bookingId}),
        )
        .timeout(const Duration(seconds: 45));
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    if (r.statusCode != 200) {
      messenger.showSnackBar(SnackBar(
          content: Text((body['message'] ?? 'Impossible de partager.')
              .toString())));
      return;
    }
    final url = body['url'] as String;
    final text = 'Je suis en route avec Luxora. '
        'Suivez ma course en direct : $url';
    var ok = false;
    try {
      ok = await launchUrl(
        Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!ok) {
      try {
        ok = await launchUrl(
            Uri(scheme: 'sms', queryParameters: {'body': text}));
      } catch (_) {}
    }
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text('Lien de suivi : $url')));
    }
  } catch (_) {
    messenger.showSnackBar(const SnackBar(
        content: Text('Impossible de partager. Vérifiez la connexion.')));
  }
}
