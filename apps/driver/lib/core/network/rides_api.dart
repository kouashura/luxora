import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

/// Fin de course : le serveur calcule le prix et la commission.
class RidesApi {
  static const _base = String.fromEnvironment('OTP_API_URL');

  Future<void> complete(String bookingId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Non connecté.');
    Object? lastError;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final token = await user.getIdToken();
        final res = await http
            .post(
              Uri.parse('$_base/rides/complete'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({'bookingId': bookingId}),
            )
            .timeout(const Duration(seconds: 45));
        if (res.statusCode == 200) return;
        var code = 'server_error';
        try {
          code = (jsonDecode(res.body) as Map)['error']?.toString() ?? code;
        } catch (_) {}
        if (res.statusCode < 500 && res.statusCode != 401) {
          throw StateError(_human(code));
        }
        lastError = StateError(_human(code));
      } on StateError {
        rethrow;
      } catch (e) {
        lastError = e;
      }
      await Future<void>.delayed(Duration(seconds: 2 + attempt * 3));
    }
    throw StateError(
      'Impossible de terminer la course pour le moment. '
      'Vérifiez votre connexion et réessayez. ($lastError)',
    );
  }

  /// Démarrage de la course avec le code de départ donné par le client.
  Future<void> start(String bookingId, String pin) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Non connecté.');
    final token = await user.getIdToken();
    final res = await http
        .post(
          Uri.parse('$_base/rides/start'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'bookingId': bookingId, 'pin': pin}),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode == 200) return;
    var body = <String, dynamic>{};
    try {
      body = (jsonDecode(res.body) as Map).cast<String, dynamic>();
    } catch (_) {}
    final code = body['error']?.toString() ?? 'server_error';
    if (code == 'bad_pin') {
      final left = body['left'];
      throw StateError(left is num
          ? 'Code incorrect. Encore $left essai${left > 1 ? 's' : ''}.'
          : 'Code incorrect.');
    }
    if (code == 'pin_locked') {
      throw StateError(
          'Trop d\'erreurs. Réessayez dans ${body['wait'] ?? 10} min ou contactez le support.');
    }
    if (code == 'not_arrived') {
      throw StateError('Signalez d\'abord votre arrivée au point de départ.');
    }
    throw StateError(_human(code));
  }

  String _human(String code) {
    switch (code) {
      case 'not_in_progress':
        return "La course n'est pas en cours.";
      case 'not_your_ride':
        return "Cette course ne vous est pas attribuée.";
      case 'not_found':
        return 'Course introuvable.';
      case 'no_price':
        return 'Prix de la course indisponible. Contactez le support.';
      case 'session_expired':
      case 'not_signed_in':
        return 'Session expirée. Reconnectez-vous.';
      default:
        return 'Erreur serveur. Réessayez dans un instant.';
    }
  }
}
