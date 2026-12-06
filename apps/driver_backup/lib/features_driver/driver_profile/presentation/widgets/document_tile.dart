import 'package:flutter/material.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';

class DocumentTile extends StatelessWidget {
  const DocumentTile({
    super.key,
    required this.icon,
    required this.title,
    required this.isUploaded,
  });

  final IconData icon;
  final String title;
  final bool isUploaded;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(12),
        border: isUploaded
            ? Border.all(
                color: LuxoraColors.success.withOpacity(0.3),
                width: 1,
              )
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isUploaded
                  ? LuxoraColors.success.withOpacity(0.15)
                  : LuxoraColors.charcoal,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isUploaded ? Icons.check_rounded : icon,
              size: 18,
              color: isUploaded
                  ? LuxoraColors.success
                  : LuxoraColors.textSecondary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
            ),
          ),
          Text(
            isUploaded ? 'Fourni' : 'Manquant',
            style: LuxoraTextStyles.caption.copyWith(
              fontSize: 11,
              color: isUploaded
                  ? LuxoraColors.success
                  : LuxoraColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
