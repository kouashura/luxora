import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/components/buttons/luxora_primary_button.dart';
import '../../../../../design_system/components/inputs/luxora_text_field.dart';
import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/support.dart';
import '../providers/support_provider.dart';

class ReportIncidentPage extends ConsumerStatefulWidget {
  const ReportIncidentPage({super.key});

  @override
  ConsumerState<ReportIncidentPage> createState() =>
      _ReportIncidentPageState();
}

class _ReportIncidentPageState
    extends ConsumerState<ReportIncidentPage> {
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  String _category = 'course';
  TicketPriority _priority = TicketPriority.normal;

  final _categories = [
    ('course', 'Course', Icons.directions_car_outlined),
    ('paiement', 'Paiement', Icons.payment_outlined),
    ('client', 'Client', Icons.person_outline_rounded),
    ('technique', 'Technique', Icons.build_outlined),
    ('autre', 'Autre', Icons.more_horiz_rounded),
  ];

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final id = await ref.read(supportActionProvider.notifier).createTicket(
          subject: _subjectController.text.trim(),
          message: _messageController.text.trim(),
          category: _category,
          priority: _priority,
        );

    if (!mounted) return;

    if (id != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Incident signalé.')),
      );
      Navigator.of(context).pop();
    } else {
      final error = ref.read(supportActionProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'Erreur')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(supportActionProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'SUPPORT',
        title: 'Signaler',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Text(
                'Signaler\nun incident.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
              ),
              const SizedBox(height: 12),
              Text(
                'Décrivez votre problème, notre équipe vous répondra.',
                style: LuxoraTextStyles.bodyMedium,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              Text(
                'CATÉGORIE',
                style: LuxoraTextStyles.overline.copyWith(
                  fontSize: 10,
                  color: LuxoraColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in _categories)
                    _CategoryChip(
                      label: c.$2,
                      icon: c.$3,
                      isSelected: _category == c.$1,
                      onTap: () => setState(() => _category = c.$1),
                    ),
                ],
              ),

              const SizedBox(height: LuxoraSpacing.lg),

              Text(
                'PRIORITÉ',
                style: LuxoraTextStyles.overline.copyWith(
                  fontSize: 10,
                  color: LuxoraColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  for (final p in TicketPriority.values)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _PriorityChip(
                          label: p.label,
                          isSelected: _priority == p,
                          onTap: () => setState(() => _priority = p),
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(height: LuxoraSpacing.lg),

              LuxoraTextField(
                controller: _subjectController,
                label: 'Sujet',
                hint: 'Résumé en une phrase',
                prefixIcon: Icons.title_rounded,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Sujet requis' : null,
              ),

              const SizedBox(height: LuxoraSpacing.lg),

              LuxoraTextField(
                controller: _messageController,
                label: 'Description',
                hint: 'Décrivez ce qui s\'est passé…',
                prefixIcon: Icons.description_outlined,
                maxLines: 5,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Description requise' : null,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              LuxoraPrimaryButton(
                label: 'Envoyer',
                icon: Icons.send_rounded,
                isLoading: state.isLoading,
                onPressed: _submit,
              ),

              const SizedBox(height: LuxoraSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? LuxoraColors.champagne.withOpacity(0.15)
              : LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(10),
          border: isSelected
              ? Border.all(color: LuxoraColors.champagne, width: 1)
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected
                  ? LuxoraColors.champagne
                  : LuxoraColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: LuxoraTextStyles.labelMedium.copyWith(
                fontSize: 12,
                color: isSelected
                    ? LuxoraColors.champagne
                    : LuxoraColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriorityChip extends StatelessWidget {
  const _PriorityChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? LuxoraColors.champagne.withOpacity(0.15)
              : LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(10),
          border: isSelected
              ? Border.all(color: LuxoraColors.champagne, width: 1)
              : null,
        ),
        child: Center(
          child: Text(
            label,
            style: LuxoraTextStyles.labelMedium.copyWith(
              fontSize: 11,
              color: isSelected
                  ? LuxoraColors.champagne
                  : LuxoraColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
