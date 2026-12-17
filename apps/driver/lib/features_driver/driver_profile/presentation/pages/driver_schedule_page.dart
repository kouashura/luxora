import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';

class _DaySchedule {
  _DaySchedule(this.day);

  final String day;
  bool enabled = false;
  TimeOfDay? start;
  TimeOfDay? end;
}

class DriverSchedulePage extends ConsumerStatefulWidget {
  const DriverSchedulePage({super.key});

  @override
  ConsumerState<DriverSchedulePage> createState() =>
      _DriverSchedulePageState();
}

class _DriverSchedulePageState extends ConsumerState<DriverSchedulePage> {
  final _schedule = [
    _DaySchedule('Lundi'),
    _DaySchedule('Mardi'),
    _DaySchedule('Mercredi'),
    _DaySchedule('Jeudi'),
    _DaySchedule('Vendredi'),
    _DaySchedule('Samedi'),
    _DaySchedule('Dimanche'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _hhmm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  TimeOfDay? _parseHhmm(Object? v) {
    final p = (v ?? '').toString().split(':');
    if (p.length != 2) return null;
    final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
    return (h == null || m == null) ? null : TimeOfDay(hour: h, minute: m);
  }

  DocumentReference<Map<String, dynamic>>? get _driverRef {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid == null
        ? null
        : FirebaseFirestore.instance.collection('drivers').doc(uid);
  }

  Future<void> _load() async {
    try {
      final snap = await _driverRef?.get();
      final list = snap?.data()?['schedule'];
      if (!mounted || list is! List) return;
      setState(() {
        for (var i = 0; i < _schedule.length && i < list.length; i++) {
          final m = list[i];
          if (m is! Map) continue;
          _schedule[i].enabled = m['enabled'] == true;
          _schedule[i].start = _parseHhmm(m['start']);
          _schedule[i].end = _parseHhmm(m['end']);
        }
      });
    } catch (_) {}
  }

  Future<bool> _saveSchedule() async {
    final ref = _driverRef;
    if (ref == null) return false;
    try {
      await ref.update({
        'schedule': [
          for (final d in _schedule)
            {
              'enabled': d.enabled,
              'start': _hhmm(d.start ?? const TimeOfDay(hour: 8, minute: 0)),
              'end': _hhmm(d.end ?? const TimeOfDay(hour: 18, minute: 0)),
            },
        ],
        'scheduleUpdatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _pickTime(int index, bool isStart) async {
    final initial = isStart
        ? _schedule[index].start ?? const TimeOfDay(hour: 8, minute: 0)
        : _schedule[index].end ?? const TimeOfDay(hour: 18, minute: 0);

    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );

    if (picked != null) {
      setState(() {
        if (isStart) {
          _schedule[index].start = picked;
        } else {
          _schedule[index].end = picked;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'PROFIL',
        title: 'Planning',
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  Text(
                    'Mes horaires.',
                    style: LuxoraTextStyles.displayMedium
                        .copyWith(fontSize: 28),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Indiquez vos horaires habituels. Pour recevoir des courses, passez En ligne sur l\'accueil.',
                    style: LuxoraTextStyles.bodyMedium,
                  ),

                  const SizedBox(height: LuxoraSpacing.xl),

                  for (var i = 0; i < _schedule.length; i++) ...[
                    _DayTile(
                      schedule: _schedule[i],
                      onToggle: (v) =>
                          setState(() => _schedule[i].enabled = v),
                      onPickStart: () => _pickTime(i, true),
                      onPickEnd: () => _pickTime(i, false),
                    ),
                    const SizedBox(height: 8),
                  ],

                  const SizedBox(height: LuxoraSpacing.lg),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: LuxoraPrimaryButton(
              label: 'Enregistrer',
              icon: Icons.check_rounded,
              onPressed: () async {
                final ok = await _saveSchedule();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(ok
                      ? 'Horaires enregistrés.'
                      : 'Enregistrement impossible. Réessayez.'),
                ));
                if (ok) Navigator.of(context).pop();
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({
    required this.schedule,
    required this.onToggle,
    required this.onPickStart,
    required this.onPickEnd,
  });

  final _DaySchedule schedule;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;

  String _fmt(TimeOfDay? t) {
    if (t == null) return '--:--';
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(12),
        border: schedule.enabled
            ? Border.all(
                color: LuxoraColors.champagne.withOpacity(0.3),
                width: 1,
              )
            : null,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  schedule.day,
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
                ),
              ),
              Switch(
                value: schedule.enabled,
                onChanged: onToggle,
                activeColor: LuxoraColors.champagne,
              ),
            ],
          ),
          if (schedule.enabled) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _TimeButton(
                    label: 'Début',
                    time: _fmt(schedule.start),
                    onTap: onPickStart,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TimeButton(
                    label: 'Fin',
                    time: _fmt(schedule.end),
                    onTap: onPickEnd,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({
    required this.label,
    required this.time,
    required this.onTap,
  });

  final String label;
  final String time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: LuxoraColors.charcoal,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Text(
              label,
              style: LuxoraTextStyles.caption.copyWith(
                fontSize: 10,
                color: LuxoraColors.textTertiary,
              ),
            ),
            const Spacer(),
            Text(
              time,
              style: LuxoraTextStyles.labelMedium.copyWith(
                color: LuxoraColors.champagne,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
