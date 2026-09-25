import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../design_system/components/navigation/luxora_app_bar.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../../design_system/layouts/luxora_scaffold.dart';

/// Provider de la langue sélectionnée.
final driverLanguageProvider =
    StateNotifierProvider<DriverLanguageNotifier, String>((ref) {
  return DriverLanguageNotifier();
});

class DriverLanguageNotifier extends StateNotifier<String> {
  DriverLanguageNotifier() : super('fr') {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getString('driver_language') ?? 'fr';
  }

  Future<void> set(String code) async {
    state = code;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('driver_language', code);
  }
}

class DriverLanguagePage extends ConsumerWidget {
  const DriverLanguagePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(driverLanguageProvider);

    return LuxoraScaffold(
      scrollable: false,
      appBar: const LuxoraAppBar(
        forceBackButton: true,
        overline: 'PROFIL',
        title: 'Langue',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Text(
              'Langue.',
              style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 28),
            ),
            const SizedBox(height: 12),
            Text(
              'Choisissez votre langue préférée.',
              style: LuxoraTextStyles.bodyMedium,
            ),

            const SizedBox(height: LuxoraSpacing.xl),

            _LanguageTile(
              flag: '🇫🇷',
              label: 'Français',
              code: 'fr',
              isSelected: current == 'fr',
              onTap: () =>
                  ref.read(driverLanguageProvider.notifier).set('fr'),
            ),
            const SizedBox(height: 8),
            _LanguageTile(
              flag: '🇬🇧',
              label: 'English',
              code: 'en',
              isSelected: current == 'en',
              onTap: () =>
                  ref.read(driverLanguageProvider.notifier).set('en'),
            ),

            const SizedBox(height: LuxoraSpacing.xxxl),
          ],
        ),
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    required this.flag,
    required this.label,
    required this.code,
    required this.isSelected,
    required this.onTap,
  });

  final String flag;
  final String label;
  final String code;
  final bool isSelected;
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
          border: isSelected
              ? Border.all(color: LuxoraColors.champagne, width: 1.5)
              : null,
        ),
        child: Row(
          children: [
            Text(flag, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 15),
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle_rounded,
                color: LuxoraColors.champagne,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
