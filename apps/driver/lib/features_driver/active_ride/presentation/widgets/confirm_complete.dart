import 'package:flutter/material.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';

/// Demande confirmation avant de clôturer la course (action définitive).
Future<bool> confirmCompleteRide(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: LuxoraColors.graphite,
      title: const Text('Terminer la course ?'),
      content: const Text(
        'Le prix final sera calculé et la course clôturée. '
        'Cette action est définitive.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Non'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Oui, terminer'),
        ),
      ],
    ),
  );
  return ok == true;
}
