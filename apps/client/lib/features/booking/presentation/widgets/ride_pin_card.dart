import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../providers/destination_provider.dart';

const _api = String.fromEnvironment('OTP_API_URL');

/// Code de départ à donner au chauffeur à la montée.
class RidePinCard extends ConsumerStatefulWidget {
  const RidePinCard({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<RidePinCard> createState() => _RidePinCardState();
}

class _RidePinCardState extends ConsumerState<RidePinCard> {
  static final Map<String, String> _cache = {};
  String? _pin;
  bool _loading = false;
  bool _failed = false;
  bool _waSent = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _pin = _cache[widget.bookingId];
    if (_pin == null) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) throw StateError('session');
      final r = await http
          .post(
            Uri.parse('$_api/rides/pin'),
            headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
            body: jsonEncode({'bookingId': widget.bookingId}),
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) throw StateError('http ${r.statusCode}');
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      final pin = body['pin'] as String?;
      if (body['waSent'] == true && mounted) setState(() => _waSent = true);
      if (pin == null) throw StateError('pin');
      _cache[widget.bookingId] = pin;
      if (mounted) setState(() => _pin = pin);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Envoi par le serveur Luxora (modèle WhatsApp), sinon par le WhatsApp du téléphone.
  Future<void> _sendToPassenger(Passenger p) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token != null) {
        final r = await http
            .post(
              Uri.parse('$_api/rides/pin/whatsapp'),
              headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
              body: jsonEncode({'bookingId': widget.bookingId}),
            )
            .timeout(const Duration(seconds: 20));
        if (!mounted) return;
        if (r.statusCode == 200) {
          setState(() => _waSent = true);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Code envoyé à ${p.name} par WhatsApp.')),
          );
          return;
        }
        if (r.statusCode == 429) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Code déjà envoyé il y a moins de 2 minutes.')),
          );
          return;
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (mounted) await _sendWithPhone(p);
  }

  Future<void> _sendWithPhone(Passenger p) async {
    final number = p.phone.replaceAll('+', '');
    final text = Uri.encodeComponent(
      'Bonjour ${p.name}, une course Luxora a été réservée pour vous. '
      'À la montée, donnez ce code au chauffeur : $_pin',
    );
    final ok = await launchUrl(
      Uri.parse('https://wa.me/$number?text=$text'),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp introuvable sur ce téléphone.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final passenger = ref.watch(passengerProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxoraColors.champagne.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_outline_rounded, size: 18, color: LuxoraColors.champagne),
              const SizedBox(width: 8),
              Text(
                'CODE DE DÉPART',
                style: LuxoraTextStyles.overline.copyWith(fontSize: 10, color: LuxoraColors.champagne),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_pin != null)
            GestureDetector(
              onLongPress: () {
                Clipboard.setData(ClipboardData(text: _pin!));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Code copié.')),
                );
              },
              child: Text(
                _pin!.split('').join('  '),
                textAlign: TextAlign.center,
                style: LuxoraTextStyles.displayMedium.copyWith(
                  fontSize: 34,
                  letterSpacing: 4,
                  color: LuxoraColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            )
          else if (_loading)
            const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: LuxoraColors.champagne),
              ),
            )
          else if (_failed)
            TextButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded, color: LuxoraColors.champagne),
              label: const Text('Code indisponible. Réessayer'),
            ),
          const SizedBox(height: 10),
          Text(
            passenger == null
                ? 'Donnez ce code au chauffeur en montant. Il en a besoin pour démarrer la course. Ne le communiquez pas avant d\'être dans la voiture.'
                : 'Envoyez ce code à ${passenger.name} : le chauffeur en aura besoin pour démarrer la course.',
            style: LuxoraTextStyles.bodySmall.copyWith(fontSize: 12),
          ),
          if (passenger != null && _pin != null) ...[
            if (_waSent) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.check_circle_rounded, size: 16, color: LuxoraColors.success),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Code envoyé à ${passenger.name} par WhatsApp.',
                      style: LuxoraTextStyles.bodySmall.copyWith(fontSize: 12, color: LuxoraColors.success),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _sending ? null : () => _sendToPassenger(passenger),
              icon: const Icon(Icons.send_rounded, size: 18, color: LuxoraColors.champagne),
              label: Text(_waSent
                  ? 'Renvoyer le code par WhatsApp'
                  : 'Envoyer le code à ${passenger.name} par WhatsApp'),
              style: OutlinedButton.styleFrom(
                foregroundColor: LuxoraColors.champagne,
                side: const BorderSide(color: LuxoraColors.champagne),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
