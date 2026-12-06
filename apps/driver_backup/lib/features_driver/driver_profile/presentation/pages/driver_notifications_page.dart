import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';

class DriverNotificationsPage extends ConsumerStatefulWidget {
  const DriverNotificationsPage({super.key});

  @override
  ConsumerState<DriverNotificationsPage> createState() =>
      _DriverNotificationsPageState();
}

class _DriverNotificationsPageState
    extends ConsumerState<DriverNotificationsPage> {
  bool _pushEnabled = true;
  bool _smsEnabled = false;
  bool _emailEnabled = false;
  bool _soundEnabled = true;
  bool _vibrationEnabled = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _pushEnabled = prefs.getBool('notif_push') ?? true;
      _smsEnabled = prefs.getBool('notif_sms') ?? false;
      _emailEnabled = prefs.getBool('notif_email') ?? false;
      _soundEnabled = prefs.getBool('notif_sound') ?? true;
      _vibrationEnabled = prefs.getBool('notif_vibration') ?? true;
    });
  }

  Future<void> _save(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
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
            Text(
              'Notifications.',
              style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
            ),
            const SizedBox(height: 12),
            Text(
              'Choisissez comment nous vous contactons.',
              style: LuxoraTextStyles.bodyMedium,
            ),

            const SizedBox(height: LuxoraSpacing.xl),

            Text(
              'CANAUX',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            _NotifTile(
              icon: Icons.notifications_active_outlined,
              label: 'Notifications push',
              subtitle: 'Courses, messages, alertes',
              value: _pushEnabled,
              onChanged: (v) {
                setState(() => _pushEnabled = v);
                _save('notif_push', v);
              },
            ),
            const SizedBox(height: 8),
            _NotifTile(
              icon: Icons.sms_outlined,
              label: 'SMS',
              subtitle: 'Codes, confirmations',
              value: _smsEnabled,
              onChanged: (v) {
                setState(() => _smsEnabled = v);
                _save('notif_sms', v);
              },
            ),
            const SizedBox(height: 8),
            _NotifTile(
              icon: Icons.mail_outline_rounded,
              label: 'Email',
              subtitle: 'Récapitulatif, factures',
              value: _emailEnabled,
              onChanged: (v) {
                setState(() => _emailEnabled = v);
                _save('notif_email', v);
              },
            ),

            const SizedBox(height: LuxoraSpacing.xl),

            Text(
              'PRÉFÉRENCES',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            _NotifTile(
              icon: Icons.volume_up_outlined,
              label: 'Son',
              value: _soundEnabled,
              onChanged: (v) {
                setState(() => _soundEnabled = v);
                _save('notif_sound', v);
              },
            ),
            const SizedBox(height: 8),
            _NotifTile(
              icon: Icons.vibration_rounded,
              label: 'Vibration',
              value: _vibrationEnabled,
              onChanged: (v) {
                setState(() => _vibrationEnabled = v);
                _save('notif_vibration', v);
              },
            ),

            const SizedBox(height: LuxoraSpacing.xxxl),
          ],
        ),
      ),
    );
  }
}

class _NotifTile extends StatelessWidget {
  const _NotifTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: LuxoraColors.charcoal,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: LuxoraColors.champagne),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      fontSize: 11,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: LuxoraColors.champagne,
          ),
        ],
      ),
    );
  }
}
