import 'package:flutter/material.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';

/// Options demandées par le client (mêmes identifiants que l'app client).
class RidePreferences extends StatelessWidget {
  const RidePreferences({super.key, required this.ids});

  final List<String> ids;

  static const _labels = <String, String>{
    'silence': 'Silence',
    'music': 'Musique douce',
    'conversation': 'Conversation',
    'ac': 'Climatisation',
    'water': 'Eau fraîche',
    'wifi': 'Wi-Fi',
    'newspaper': 'Presse',
    'english': 'Anglais',
  };

  static const _icons = <String, IconData>{
    'silence': Icons.volume_off_outlined,
    'music': Icons.music_note_outlined,
    'conversation': Icons.chat_bubble_outline,
    'ac': Icons.ac_unit_outlined,
    'water': Icons.local_drink_outlined,
    'wifi': Icons.wifi_outlined,
    'newspaper': Icons.menu_book_outlined,
    'english': Icons.language_outlined,
  };

  static String label(String id) {
    final k = id.toLowerCase().trim();
    final known = _labels[k];
    if (known != null) return known;
    final t = k.replaceAll(RegExp(r'[_\-]+'), ' ').trim();
    return t.isEmpty ? id : t[0].toUpperCase() + t.substring(1);
  }

  static IconData icon(String id) =>
      _icons[id.toLowerCase().trim()] ?? Icons.check_circle_outline_rounded;

  @override
  Widget build(BuildContext context) {
    if (ids.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final id in ids)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: LuxoraColors.champagne.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
              border:
                  Border.all(color: LuxoraColors.champagne.withOpacity(0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon(id), size: 13, color: LuxoraColors.champagne),
                const SizedBox(width: 6),
                Text(
                  label(id),
                  style: LuxoraTextStyles.caption.copyWith(
                    fontSize: 11,
                    color: LuxoraColors.champagne,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
