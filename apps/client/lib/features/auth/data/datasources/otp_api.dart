import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Erreur renvoyée par le serveur de codes (champ "error").
class OtpApiException implements Exception {
  OtpApiException(this.code, {this.retryAfter});

  final String code;
  final int? retryAfter;

  @override
  String toString() => 'otp:$code';
}

/// Appels au serveur de codes WhatsApp.
class OtpApi {
  OtpApi({String? baseUrl})
      : _base = baseUrl ?? const String.fromEnvironment('OTP_API_URL');

  final String _base;

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    if (_base.isEmpty) throw OtpApiException('not_configured');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(Uri.parse('$_base$path'));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
      // 60 s : une instance Render qui dort met du temps à se réveiller.
      final res = await req.close().timeout(const Duration(seconds: 60));
      final text = await res.transform(utf8.decoder).join();
      var json = <String, dynamic>{};
      try {
        json = jsonDecode(text) as Map<String, dynamic>;
      } catch (_) {}
      if (res.statusCode >= 200 && res.statusCode < 300) return json;
      throw OtpApiException(
        (json['error'] as String?) ?? 'server',
        retryAfter: (json['retryAfter'] as num?)?.toInt(),
      );
    } on OtpApiException {
      rethrow;
    } on IOException {
      throw OtpApiException('network');
    } on TimeoutException {
      throw OtpApiException('network');
    } finally {
      client.close();
    }
  }

  /// Un identifiant contenant "@" est un e-mail, sinon un numéro.
  static Map<String, dynamic> _who(String id) => id.contains('@')
      ? {'channel': 'email', 'email': id}
      : {'phone': id};

  Future<void> requestCode(String id) => _post('/otp/request', _who(id));

  /// Retourne le jeton Firebase personnalisé.
  Future<String> verifyCode(String phone, String code) async {
    final r = await _post('/otp/verify', {..._who(phone), 'code': code});
    final token = r['token'] as String?;
    if (token == null || token.isEmpty) throw OtpApiException('server');
    return token;
  }
}
