import 'package:flutter/material.dart';

import '../../design_system/foundations/colors/luxora_colors.dart';
import '../../design_system/foundations/typography/luxora_text_styles.dart';

class DriverSplash extends StatelessWidget {
  const DriverSplash({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LuxoraColors.obsidian,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(
              color: LuxoraColors.champagne,
            ),
            const SizedBox(height: 24),
            Text(
              'LUXORA',
              style: LuxoraTextStyles.displayMedium.copyWith(
                color: LuxoraColors.champagne,
                letterSpacing: 4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'DRIVER',
              style: LuxoraTextStyles.overline.copyWith(
                color: LuxoraColors.textTertiary,
                letterSpacing: 6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
