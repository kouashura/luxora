import 'package:flutter/material.dart';

import '../../../../../design_system/components/surfaces/luxora_card.dart';
import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/entities/driver_document.dart';

class DriverDocumentSlot extends StatelessWidget {
  const DriverDocumentSlot({
    super.key,
    required this.type,
    required this.icon,
    required this.hasDocument,
    required this.onAdd,
    required this.onRemove,
    this.optional = false,
    this.uploadProgress,
  });

  final DriverDocumentType type;
  final IconData icon;
  final bool hasDocument;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  final bool optional;
  final double? uploadProgress;

  bool get _isUploading => uploadProgress != null;

  @override
  Widget build(BuildContext context) {
    return LuxoraCard(
      padding: const EdgeInsets.all(16),
      goldBorder: hasDocument,
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: hasDocument || _isUploading
                  ? LuxoraColors.champagne.withOpacity(0.15)
                  : LuxoraColors.graphite,
              borderRadius: BorderRadius.circular(12),
              border: hasDocument || _isUploading
                  ? Border.all(
                      color: LuxoraColors.champagne.withOpacity(0.4),
                      width: 0.8,
                    )
                  : null,
            ),
            child: _isUploading
                ? Padding(
                    padding: const EdgeInsets.all(10),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      value: uploadProgress,
                      color: LuxoraColors.champagne,
                    ),
                  )
                : Icon(
                    hasDocument ? Icons.check_rounded : icon,
                    size: 20,
                    color: hasDocument
                        ? LuxoraColors.champagne
                        : LuxoraColors.textSecondary,
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  optional ? '${type.label}  ·  optionnel' : type.label,
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  _isUploading
                      ? 'Envoi… ${((uploadProgress ?? 0) * 100).round()} %'
                      : hasDocument
                          ? 'Document fourni'
                          : 'À fournir',
                  style: LuxoraTextStyles.bodySmall.copyWith(
                    fontSize: 12,
                    color: _isUploading
                        ? LuxoraColors.champagne
                        : hasDocument
                            ? LuxoraColors.success
                            : LuxoraColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          if (!_isUploading && hasDocument)
            IconButton(
              icon: const Icon(
                Icons.close_rounded,
                size: 18,
                color: LuxoraColors.textSecondary,
              ),
              onPressed: onRemove,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            )
          else if (!_isUploading)
            TextButton(
              onPressed: onAdd,
              style: TextButton.styleFrom(
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 8,
                ),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Ajouter',
                style: LuxoraTextStyles.labelMedium.copyWith(
                  color: LuxoraColors.champagne,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
