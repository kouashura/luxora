import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';

const int kFreePauseMinutes = 5;
const double kPauseRatePerMinute = 500;

class PauseBanner extends StatefulWidget {
  const PauseBanner({
    super.key,
    required this.since,
    this.previousSeconds = 0,
  });

  final DateTime since;
  final int previousSeconds;

  @override
  State<PauseBanner> createState() => _PauseBannerState();
}

class _PauseBannerState extends State<PauseBanner> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var live = DateTime.now().difference(widget.since).inSeconds;
    if (live < 0) live = 0;
    final total = widget.previousSeconds + live;
    final mm = (total ~/ 60).toString().padLeft(2, '0');
    final ss = (total % 60).toString().padLeft(2, '0');
    final over = total - kFreePauseMinutes * 60;
    final cost = over <= 0 ? 0 : (over / 60).ceil() * kPauseRatePerMinute;
    final freeLeft = over >= 0 ? 0 : (-over / 60).ceil();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LuxoraColors.graphite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxoraColors.champagne.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.pause_circle_filled_rounded,
              color: LuxoraColors.champagne),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Votre course est en pause',
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  cost > 0
                      ? 'Supplément de pause : ${cost.toStringAsFixed(0)} F'
                      : 'Gratuit : encore $freeLeft min, puis '
                          '${kPauseRatePerMinute.toStringAsFixed(0)} F/min',
                  style: LuxoraTextStyles.bodySmall.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            '$mm:$ss',
            style: LuxoraTextStyles.labelLarge
                .copyWith(fontSize: 20, color: LuxoraColors.champagne),
          ),
        ],
      ),
    );
  }
}
