import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../../../design_system/foundations/colors/luxora_colors.dart';

const _api = String.fromEnvironment('OTP_API_URL');
const _red = Color(0xFFD64545);
const _redDeep = Color(0xFF8E1F1F);
const _serif = 'PlayfairDisplay';
const _sans = 'Manrope';

class SosPage extends StatefulWidget {
  const SosPage({super.key});
  @override
  State<SosPage> createState() => _SosPageState();
}

class _SosPageState extends State<SosPage> with TickerProviderStateMixin {
  Map<String, dynamic> _contact = {};
  String _status = '';
  bool _statusError = false;
  bool _busy = false;
  late final AnimationController _hold;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _hold = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          HapticFeedback.heavyImpact();
          _hold.reset();
          _alert();
        }
      });
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
    _load();
  }

  @override
  void dispose() {
    _hold.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _setStatus(String s, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _status = s;
      _statusError = error;
    });
  }

  Future<Map<String, dynamic>> _send(String path, {Object? body, bool post = true}) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    final uri = Uri.parse('$_api$path');
    final headers = {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};
    final r = await (post
            ? http.post(uri, headers: headers, body: jsonEncode(body ?? {}))
            : http.get(uri, headers: headers))
        .timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw Exception('${r.statusCode}');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  Future<void> _load() async {
    try {
      final c = await _send('/sos/contact', post: false);
      if (mounted) setState(() => _contact = c);
    } catch (_) {
      _setStatus('Contact non chargé. Vérifiez la connexion.', error: true);
    }
  }

  Future<void> _edit() async {
    final name = TextEditingController(text: _contact['name'] as String?);
    final phone = TextEditingController(text: _contact['phone'] as String?);
    InputDecoration deco(String label) => InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(fontFamily: _sans, color: LuxoraColors.textSecondary),
          enabledBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: LuxoraColors.divider),
          ),
          focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: LuxoraColors.champagne),
          ),
        );
    const field = TextStyle(fontFamily: _sans, color: LuxoraColors.ivory);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: LuxoraColors.charcoal,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Personne de confiance',
          style: TextStyle(fontFamily: _serif, color: LuxoraColors.ivory, fontSize: 22),
        ),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, style: field, decoration: deco('Nom')),
          const SizedBox(height: 8),
          TextField(
            controller: phone,
            style: field,
            keyboardType: TextInputType.phone,
            decoration: deco('Numéro WhatsApp'),
          ),
          const SizedBox(height: 16),
          const Text(
            'En enregistrant, vous confirmez que cette personne accepte de recevoir vos alertes.',
            style: TextStyle(fontFamily: _sans, fontSize: 12.5, height: 1.4, color: LuxoraColors.textSecondary),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annuler', style: TextStyle(color: LuxoraColors.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: LuxoraColors.champagne,
              foregroundColor: LuxoraColors.obsidian,
            ),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final c = await _send('/sos/contact', body: {'name': name.text, 'phone': phone.text});
      if (mounted) setState(() => _contact = c);
      _setStatus('Personne de confiance enregistrée.');
    } catch (_) {
      _setStatus('Numéro refusé ou connexion indisponible.', error: true);
    }
  }

  Future<void> _alert() async {
    if (_busy) return;
    var left = 3;
    Timer? timer;
    final go = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        timer ??= Timer.periodic(const Duration(seconds: 1), (t) {
          if (--left <= 0) {
            t.cancel();
            Navigator.pop(c, true);
          } else {
            set(() {});
          }
        });
        return AlertDialog(
          backgroundColor: LuxoraColors.charcoal,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Alerte dans $left s',
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: _serif, color: LuxoraColors.ivory, fontSize: 24),
          ),
          content: const Text(
            'Votre personne de confiance va recevoir votre alerte et votre trajet.',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: _sans, color: LuxoraColors.textSecondary, height: 1.4),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: LuxoraColors.ivory,
                side: const BorderSide(color: LuxoraColors.ivory),
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              ),
              onPressed: () => Navigator.pop(c, false),
              child: const Text('ANNULER', style: TextStyle(letterSpacing: 1.5)),
            ),
          ],
        );
      }),
    );
    timer?.cancel();
    if (go != true || !mounted) return;
    setState(() => _busy = true);
    _setStatus('Envoi de l’alerte…');
    String? url;
    var sent = false;
    try {
      final r = await _send('/sos/alert');
      sent = r['sent'] == true;
      url = r['url'] as String?;
    } catch (_) {}
    if (sent) {
      _setStatus('Alerte transmise sur WhatsApp. Appelez aussi les secours si nécessaire.');
    } else {
      final phone = (_contact['phone'] as String?) ?? '';
      final text = 'SOS Luxora : j’ai besoin d’aide, appelez-moi.${url == null ? '' : ' Mon trajet : $url'}';
      var opened = false;
      if (phone.isNotEmpty) {
        try {
          opened = await launchUrl(
            Uri.parse('https://wa.me/${phone.substring(1)}?text=${Uri.encodeComponent(text)}'),
            mode: LaunchMode.externalApplication,
          );
        } catch (_) {}
      }
      if (opened) {
        _setStatus('PAS ENCORE ENVOYÉ : appuyez sur Envoyer dans WhatsApp.', error: true);
      } else if (phone.isEmpty) {
        _setStatus('Aucune personne de confiance. Ajoutez-en une et appelez les secours.', error: true);
      } else {
        _setStatus('ALERTE NON ENVOYÉE. Appelez les secours.', error: true);
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  void _release() {
    if (_hold.status != AnimationStatus.completed) _hold.reverse();
  }

  Widget _sosButton() {
    const size = 200.0;
    return GestureDetector(
      onTapDown: (_) {
        if (_busy) return;
        HapticFeedback.mediumImpact();
        _hold.forward(from: 0);
      },
      onTapUp: (_) => _release(),
      onTapCancel: _release,
      child: AnimatedBuilder(
        animation: Listenable.merge([_hold, _pulse]),
        builder: (context, _) {
          final p = _pulse.value;
          final holding = _hold.value > 0;
          return SizedBox(
            width: size + 70,
            height: size + 70,
            child: Stack(alignment: Alignment.center, children: [
              Container(
                width: size + 70 * p,
                height: size + 70 * p,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _red.withOpacity(0.22 * (1 - p)),
                ),
              ),
              SizedBox(
                width: size + 16,
                height: size + 16,
                child: CircularProgressIndicator(
                  value: _hold.value,
                  strokeWidth: 5,
                  color: LuxoraColors.ivory,
                  backgroundColor: Colors.white10,
                ),
              ),
              AnimatedScale(
                scale: holding ? 0.96 : 1,
                duration: const Duration(milliseconds: 150),
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(colors: [_red, _redDeep], radius: 0.85),
                    boxShadow: [
                      BoxShadow(color: _red.withOpacity(0.45), blurRadius: 40, spreadRadius: 2),
                    ],
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (_busy)
                      const SizedBox(
                        width: 40,
                        height: 40,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                      )
                    else
                      const Text(
                        'SOS',
                        style: TextStyle(
                          fontFamily: _serif,
                          fontSize: 56,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 3,
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      _busy ? 'Envoi…' : (holding ? 'Maintenez…' : 'Maintenir 2 s'),
                      style: const TextStyle(
                        fontFamily: _sans,
                        fontSize: 13,
                        color: Colors.white70,
                        letterSpacing: 1,
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
          );
        },
      ),
    );
  }

  Widget _statusCard() {
    final c = _statusError ? _red : LuxoraColors.success;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.withOpacity(0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.withOpacity(0.45), width: 0.6),
      ),
      child: Row(children: [
        Icon(
          _statusError ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded,
          color: LuxoraColors.ivory,
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _status,
            style: const TextStyle(fontFamily: _sans, fontSize: 13.5, height: 1.4, color: LuxoraColors.ivory),
          ),
        ),
      ]),
    );
  }

  Widget _section(String t) => Text(
        t.toUpperCase(),
        style: const TextStyle(
          fontFamily: _sans,
          fontSize: 11,
          letterSpacing: 2.5,
          fontWeight: FontWeight.w600,
          color: LuxoraColors.champagne,
        ),
      );

  Widget _contactCard() {
    final name = (_contact['name'] as String?)?.trim() ?? '';
    final phone = (_contact['phone'] as String?) ?? '';
    final has = name.isNotEmpty;
    return Material(
      color: LuxoraColors.charcoal,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _edit,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LuxoraColors.dividerGold, width: 0.6),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: LuxoraColors.graphite,
              child: has
                  ? Text(
                      name[0].toUpperCase(),
                      style: const TextStyle(fontFamily: _serif, fontSize: 18, color: LuxoraColors.champagne),
                    )
                  : const Icon(Icons.person_add_alt_1_rounded, color: LuxoraColors.champagne, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  has ? name : 'Ajouter une personne de confiance',
                  style: const TextStyle(
                    fontFamily: _sans,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: LuxoraColors.ivory,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  has ? phone : 'Elle recevra votre alerte et votre trajet sur WhatsApp.',
                  style: const TextStyle(fontFamily: _sans, fontSize: 12.5, color: LuxoraColors.textSecondary),
                ),
              ]),
            ),
            Icon(has ? Icons.edit_outlined : Icons.add_rounded, color: LuxoraColors.champagne, size: 20),
          ]),
        ),
      ),
    );
  }

  Widget _callTile(IconData icon, String label, String number) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: LuxoraColors.charcoal,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => launchUrl(Uri(scheme: 'tel', path: number)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                Icon(icon, color: LuxoraColors.champagne, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(fontFamily: _sans, fontSize: 15, color: LuxoraColors.ivory),
                  ),
                ),
                Text(
                  number,
                  style: const TextStyle(
                    fontFamily: _serif,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: LuxoraColors.champagne,
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: LuxoraColors.graphite),
                  child: const Icon(Icons.call_rounded, size: 18, color: LuxoraColors.ivory),
                ),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LuxoraColors.obsidian,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: LuxoraColors.ivory, size: 20),
              ),
            ),
            const SizedBox(height: 4),
            _section('Sécurité'),
            const SizedBox(height: 6),
            const Text(
              'Urgence',
              style: TextStyle(
                fontFamily: _serif,
                fontSize: 34,
                fontWeight: FontWeight.w600,
                color: LuxoraColors.ivory,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Maintenez le bouton 2 secondes pour alerter votre personne de confiance avec votre trajet en direct.',
              style: TextStyle(fontFamily: _sans, fontSize: 14, height: 1.5, color: LuxoraColors.textSecondary),
            ),
            const SizedBox(height: 24),
            Center(child: _sosButton()),
            const SizedBox(height: 12),
            if (_status.isNotEmpty) _statusCard(),
            const SizedBox(height: 28),
            _section('Personne de confiance'),
            const SizedBox(height: 12),
            _contactCard(),
            const SizedBox(height: 28),
            _section("Numéros d'urgence"),
            const SizedBox(height: 12),
            _callTile(Icons.local_police_outlined, 'Police secours', '170'),
            _callTile(Icons.local_fire_department_outlined, 'Sapeurs-pompiers', '180'),
            _callTile(Icons.medical_services_outlined, 'SAMU', '185'),
          ],
        ),
      ),
    );
  }
}
