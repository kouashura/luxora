import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';
import '../../domain/entities/support.dart';
import '../providers/support_provider.dart';

const String _supportPhone = '+2250711958528';
const String _supportEmail = 'contact@shurahr.com';
const String _supportWhatsApp = '2250711958528';

class DriverSupportPage extends ConsumerWidget {
  const DriverSupportPage({super.key});

  Future<void> _launch(BuildContext context, Uri uri, String error) async {
    try {
      final ok = await canLaunchUrl(uri);
      if (ok) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    } catch (_) {}

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }

  Future<void> _call(BuildContext context) => _launch(
        context,
        Uri(scheme: 'tel', path: _supportPhone),
        'Impossible de lancer l\'appel.',
      );

  Future<void> _email(BuildContext context) {
    final subject = Uri.encodeComponent('Support LUXORA — Demande d\'aide');
    final body = Uri.encodeComponent(
      'Bonjour l\'équipe LUXORA,\n\n'
      'Je rencontre le problème suivant :\n\n'
      '_(décrivez votre problème)_\n\n'
      'Merci d\'avance.',
    );
    return _launch(
      context,
      Uri.parse('mailto:$_supportEmail?subject=$subject&body=$body'),
      'Impossible d\'ouvrir l\'app mail.',
    );
  }

  Future<void> _whatsApp(BuildContext context) {
    final text =
        Uri.encodeComponent('Bonjour l\'équipe LUXORA, j\'ai besoin d\'aide.');
    return _launch(
      context,
      Uri.parse('https://wa.me/$_supportWhatsApp?text=$text'),
      'WhatsApp n\'est pas installé.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final faq = ref.watch(faqProvider);
    final ticketsAsync = ref.watch(ticketsProvider);

    return LuxoraScaffold(
      scrollable: false,
      applyPadding: false,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Text(
                'AIDE',
                style: LuxoraTextStyles.overline.copyWith(
                  fontSize: 10,
                  color: LuxoraColors.textTertiary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Support.',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
              ),
              const SizedBox(height: 8),
              Text(
                'Notre équipe est là 24/7.',
                style: LuxoraTextStyles.bodyMedium,
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: 'Chat',
                      onTap: () => context.push('/profile/support/chat'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.report_problem_outlined,
                      label: 'Incident',
                      onTap: () =>
                          context.push('/profile/support/report-incident'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.phone_outlined,
                      label: 'Appeler',
                      onTap: () => _call(context),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: LuxoraSpacing.xl),

              ticketsAsync.maybeWhen(
                data: (tickets) {
                  if (tickets.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'MES TICKETS',
                        style: LuxoraTextStyles.overline.copyWith(
                          fontSize: 10,
                          color: LuxoraColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final t in tickets.take(3)) ...[
                        _TicketTile(ticket: t),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: LuxoraSpacing.lg),
                    ],
                  );
                },
                orElse: () => const SizedBox.shrink(),
              ),

              Text(
                'FAQ',
                style: LuxoraTextStyles.overline.copyWith(
                  fontSize: 10,
                  color: LuxoraColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              for (final item in faq) ...[
                _FaqTile(item: item),
                const SizedBox(height: 8),
              ],

              const SizedBox(height: LuxoraSpacing.xl),

              Text(
                'CONTACT DIRECT',
                style: LuxoraTextStyles.overline.copyWith(
                  fontSize: 10,
                  color: LuxoraColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),

              _ContactTile(
                icon: Icons.phone_outlined,
                label: 'Appeler le support',
                subtitle: _supportPhone,
                onTap: () => _call(context),
              ),
              const SizedBox(height: 8),
              _ContactTile(
                icon: Icons.mail_outline_rounded,
                label: 'Email',
                subtitle: _supportEmail,
                onTap: () => _email(context),
              ),
              const SizedBox(height: 8),
              _ContactTile(
                icon: Icons.chat_rounded,
                label: 'WhatsApp',
                subtitle: _supportPhone,
                onTap: () => _whatsApp(context),
              ),

              const SizedBox(height: LuxoraSpacing.xxxl),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: LuxoraColors.champagne.withOpacity(0.2),
            width: 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 24, color: LuxoraColors.champagne),
            const SizedBox(height: 8),
            Text(
              label,
              style: LuxoraTextStyles.labelMedium.copyWith(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketTile extends StatelessWidget {
  const _TicketTile({required this.ticket});

  final SupportTicket ticket;

  Color get _statusColor {
    switch (ticket.status) {
      case TicketStatus.open:
      case TicketStatus.inProgress:
        return LuxoraColors.champagne;
      case TicketStatus.resolved:
        return LuxoraColors.success;
      case TicketStatus.closed:
        return LuxoraColors.textTertiary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _statusColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.confirmation_number_outlined,
            size: 18,
            color: _statusColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ticket.subject,
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  ticket.status.label,
                  style: LuxoraTextStyles.caption.copyWith(
                    fontSize: 10,
                    color: _statusColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqTile extends StatefulWidget {
  const _FaqTile({required this.item});

  final FaqItem item;

  @override
  State<_FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<_FaqTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => setState(() => _expanded = !_expanded),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: LuxoraColors.graphite,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.item.question,
                    style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 13),
                  ),
                ),
                Icon(
                  _expanded ? Icons.remove_rounded : Icons.add_rounded,
                  size: 18,
                  color: LuxoraColors.champagne,
                ),
              ],
            ),
            if (_expanded) ...[
              const SizedBox(height: 12),
              Text(
                widget.item.answer,
                style: LuxoraTextStyles.bodySmall.copyWith(
                  fontSize: 12,
                  color: LuxoraColors.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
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
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: LuxoraTextStyles.bodySmall.copyWith(
                      fontSize: 11,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 12,
              color: LuxoraColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
