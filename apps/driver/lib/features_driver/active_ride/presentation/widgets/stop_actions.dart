import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const _stopsApi = String.fromEnvironment('OTP_API_URL');

/// Signale l'arrivée à l'arrêt suivant ("arrive") ou le départ de cet arrêt ("leave").
Future<void> stopProgress(BuildContext context, String bookingId, String action) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('session');
    final r = await http
        .post(
          Uri.parse('$_stopsApi/rides/stops/progress'),
          headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
          body: jsonEncode({'bookingId': bookingId, 'action': action}),
        )
        .timeout(const Duration(seconds: 15));
    if (r.statusCode == 200) {
      messenger.showSnackBar(SnackBar(
        content: Text(action == 'arrive'
            ? 'Arrêt signalé : 3 minutes d\'attente gratuites, puis 500 F/min.'
            : 'C\'est reparti.'),
      ));
      return;
    }
    final e = (jsonDecode(r.body) as Map<String, dynamic>)['error'];
    messenger.showSnackBar(SnackBar(
      content: Text(e == 'too_far'
          ? 'Vous êtes à plus de 500 m de l\'arrêt.'
          : 'Action impossible. Réessayez.'),
    ));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('Pas de connexion. Réessayez.')));
  }
}
