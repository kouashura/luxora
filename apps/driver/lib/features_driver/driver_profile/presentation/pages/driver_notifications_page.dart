import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:luxora_driver/design_system/components/navigation/luxora_app_bar.dart';
import 'package:luxora_driver/design_system/foundations/colors/luxora_colors.dart';
import 'package:luxora_driver/design_system/foundations/spacing/luxora_spacing.dart';
import 'package:luxora_driver/design_system/foundations/typography/luxora_text_styles.dart';
import 'package:luxora_driver/design_system/layouts/luxora_scaffold.dart';
import 'package:permission_handler/permission_handler.dart';

class DriverNotificationsPage extends StatefulWidget {
  const DriverNotificationsPage({super.key});

  @override
  State<DriverNotificationsPage> createState() =>
      _DriverNotificationsPageState();
}

class _DriverNotificationsPageState extends State<DriverNotificationsPage> {
  bool _push = true;
  bool _loaded = false;

  DocumentReference<Map<String, dynamic>>? get _ref {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null
        ? null
        : FirebaseFirestore.instance.collection('drivers').doc(uid);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final snap = await _ref?.get();
      if (!mounted) return;
      setState(() {
        _push = snap?.data()?['notifPush'] != false;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _toggle(bool v) async {
    setState(() => _push = v);
    try {
      await _ref?.update({'notifPush': v});
    } catch (_) {
      if (!mounted) return;
      setState(() => _push = !v);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enregistrement impossible. Réessayez.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'PROFIL',
        title: 'Notifications',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Text('Notifications.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28)),
            const SizedBox(height: 12),
            Text(
              'Alertes de nouvelles courses et messages des clients, '
              "même lorsque l'application est fermée.",
              style: LuxoraTextStyles.bodyMedium,
            ),
            const SizedBox(height: LuxoraSpacing.xl),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(14),
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: LuxoraColors.champagne,
                title: const Text('Notifications push'),
                subtitle: const Text('Courses, messages, alertes'),
                value: _push,
                onChanged: _loaded ? _toggle : null,
              ),
            ),
            if (!_push) ...[
              const SizedBox(height: 12),
              Text(
                "Désactivées : vous ne serez plus alerté d'une nouvelle course "
                "tant que l'application est fermée ou l'écran éteint.",
                style: LuxoraTextStyles.bodyMedium
                    .copyWith(color: LuxoraColors.error),
              ),
            ],
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(14),
              ),
              child: ListTile(
                leading: const Icon(Icons.tune_rounded),
                title: const Text('Son et vibration'),
                subtitle: const Text('Réglages du téléphone pour Luxora'),
                trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                onTap: openAppSettings,
              ),
            ),
            const SizedBox(height: LuxoraSpacing.xxxl),
          ],
        ),
      ),
    );
  }
}
