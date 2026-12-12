import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

class WalletApiException implements Exception {
  WalletApiException(this.code);
  final String code;

  @override
  String toString() => 'wallet:$code';
}

/// Recharge via le serveur : seul le serveur crédite le solde.
class WalletApi {
  WalletApi({String? baseUrl})
      : _base = baseUrl ?? const String.fromEnvironment('OTP_API_URL');

  final String _base;

  Future<Map<String, dynamic>> _post(
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (_base.isEmpty) throw WalletApiException('not_configured');
    final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (idToken == null) throw WalletApiException('unauthenticated');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(Uri.parse('$_base$path'));
      req.headers.contentType = ContentType.json;
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $idToken');
      req.write(jsonEncode(body ?? <String, dynamic>{}));
      final res = await req.close().timeout(const Duration(seconds: 60));
      final text = await res.transform(utf8.decoder).join();
      var json = <String, dynamic>{};
      try {
        json = jsonDecode(text) as Map<String, dynamic>;
      } catch (_) {}
      if (res.statusCode >= 200 && res.statusCode < 300) return json;
      throw WalletApiException((json['error'] as String?) ?? 'server');
    } on WalletApiException {
      rethrow;
    } on IOException {
      throw WalletApiException('network');
    } on TimeoutException {
      throw WalletApiException('network');
    } finally {
      client.close();
    }
  }

  Future<String> startRecharge({
    required int amount,
    required String operator,
    required String phone,
    String? otp,
  }) async {
    final r = await _post('/wallet/recharge', {
      'amount': amount,
      'operator': operator,
      'phone': phone,
      if (otp != null) 'otp': otp,
    });
    final id = r['id'] as String?;
    if (id == null) throw WalletApiException('server');
    return id;
  }

  /// Comme startRecharge, mais renvoie aussi le lien de paiement (Wave).
  Future<({String id, String? url})> startRechargeWithUrl({
    required int amount,
    required String operator,
    required String phone,
    String? otp,
  }) async {
    final r = await _post('/wallet/recharge', {
      'amount': amount,
      'operator': operator,
      'phone': phone,
      if (otp != null) 'otp': otp,
    });
    final id = r['id'] as String?;
    if (id == null) throw WalletApiException('server');
    final u = r['url'] as String?;
    return (id: id, url: (u != null && u.startsWith('https://')) ? u : null);
  }

  Future<String> check(String id) async {
    final r = await _post('/wallet/recharge/$id/check');
    return (r['status'] as String?) ?? 'pending';
  }
}
