import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

const _api = String.fromEnvironment('OTP_API_URL');

class SosPage extends StatefulWidget {
  const SosPage({super.key});
  @override
  State<SosPage> createState() => _SosPageState();
}

class _SosPageState extends State<SosPage> {
  Map<String, dynamic> _contact = {};
  String _status = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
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
      if (mounted) setState(() => _status = 'Contact non chargé. Vérifiez la connexion.');
    }
  }

  Future<void> _edit() async {
    final name = TextEditingController(text: _contact['name'] as String?);
    final phone = TextEditingController(text: _contact['phone'] as String?);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Personne de confiance'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Nom')),
          TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Numéro WhatsApp')),
          const SizedBox(height: 12),
          const Text('En enregistrant, vous confirmez que cette personne accepte de recevoir vos alertes.'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Enregistrer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final c = await _send('/sos/contact', body: {'name': name.text, 'phone': phone.text});
      if (mounted) setState(() { _contact = c; _status = 'Contact enregistré.'; });
    } catch (_) {
      if (mounted) setState(() => _status = 'Numéro refusé ou connexion indisponible.');
    }
  }

  Future<void> _alert() async {
    if (_busy) return;
    var left = 5;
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
          title: Text('Alerte dans $left s'),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('ANNULER'))],
        );
      }),
    );
    timer?.cancel();
    if (go != true || !mounted) return;
    setState(() { _busy = true; _status = 'Envoi…'; });
    String? url;
    var sent = false;
    try {
      final r = await _send('/sos/alert');
      sent = r['sent'] == true;
      url = r['url'] as String?;
    } catch (_) {}
    if (sent) {
      _status = 'Alerte transmise à WhatsApp. Appelez aussi les secours.';
    } else {
      final phone = (_contact['phone'] as String?) ?? '';
      final text = 'SOS Luxora : j’ai besoin d’aide, appelez-moi.${url == null ? '' : ' Mon trajet : $url'}';
      var opened = false;
      if (phone.isNotEmpty) {
        try {
          opened = await launchUrl(
              Uri.parse('https://wa.me/${phone.substring(1)}?text=${Uri.encodeComponent(text)}'),
              mode: LaunchMode.externalApplication);
        } catch (_) {}
      }
      _status = opened
          ? 'PAS ENCORE ENVOYÉ : appuyez sur Envoyer dans WhatsApp.'
          : 'ALERTE NON ENVOYÉE. Appelez les secours.';
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _call(String label, String number) => Expanded(
        child: OutlinedButton(
          onPressed: () => launchUrl(Uri(scheme: 'tel', path: number)),
          child: Text('$label\n$number', textAlign: TextAlign.center),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final name = _contact['name'] as String?;
    return Scaffold(
      appBar: AppBar(title: const Text('Urgence')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          SizedBox(
            height: 140,
            child: ElevatedButton(
              onPressed: () => setState(() => _status = 'Maintenez le bouton pour alerter.'),
              onLongPress: _alert,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
              child: const Text('SOS\nMaintenir', textAlign: TextAlign.center, style: TextStyle(fontSize: 28)),
            ),
          ),
          const SizedBox(height: 16),
          Text(_status, textAlign: TextAlign.center),
          ListTile(
            title: Text(name ?? 'Ajouter une personne de confiance'),
            subtitle: Text((_contact['phone'] as String?) ?? ''),
            trailing: const Icon(Icons.edit),
            onTap: _edit,
          ),
          const SizedBox(height: 16),
          Row(children: [
            _call('Police', '170'),
            const SizedBox(width: 8),
            _call('Pompiers', '180'),
            const SizedBox(width: 8),
            _call('SAMU', '185'),
          ]),
        ]),
      ),
    );
  }
}
