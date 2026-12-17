import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';

class DriverSupportPage extends StatelessWidget {
  const DriverSupportPage({super.key});

  Future<void> _launch(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'PROFIL',
        title: 'Aide & support',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Text(
              'Aide &\nsupport.',
              style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
            ),
            const SizedBox(height: 12),
            Text(
              'Notre équipe est là pour vous 24/7.',
              style: LuxoraTextStyles.bodyMedium,
            ),

            const SizedBox(height: LuxoraSpacing.xl),

            Text(
              'CONTACT',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            _ContactTile(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Chat en direct',
              subtitle: 'Réponse en 2 min',
              onTap: () {},
            ),
            const SizedBox(height: 8),
            _ContactTile(
              icon: Icons.phone_outlined,
              label: 'Appeler le support',
              subtitle: '+225 07 11 95 85 28',
              onTap: () => _launch('tel:+2250711958528'),
            ),
            const SizedBox(height: 8),
            _ContactTile(
              icon: Icons.mail_outline_rounded,
              label: 'Email',
              subtitle: 'contact@shurahr.com',
              onTap: () => _launch('mailto:contact@shurahr.com'),
            ),

            const SizedBox(height: LuxoraSpacing.xl),

            Text(
              'RESSOURCES',
              style: LuxoraTextStyles.overline.copyWith(
                fontSize: 10,
                color: LuxoraColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),

            _ContactTile(
              icon: Icons.help_outline_rounded,
              label: 'FAQ',
              subtitle: 'Questions fréquentes',
              onTap: () {},
            ),
            const SizedBox(height: 8),
            _ContactTile(
              icon: Icons.article_outlined,
              label: 'Guide du chauffeur',
              subtitle: 'Bonnes pratiques',
              onTap: () {},
            ),
            const SizedBox(height: 8),
            _ContactTile(
              icon: Icons.report_problem_outlined,
              label: 'Signaler un problème',
              subtitle: 'Incident, bug, abus',
              onTap: () {},
            ),

            const SizedBox(height: LuxoraSpacing.xxxl),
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
