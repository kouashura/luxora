import 'package:flutter/material.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../providers/navigation_controller.dart';

/// Bandeau de guidage : prochaine manœuvre, distance, recalcul en cours.
class NavBanner extends StatelessWidget {
  const NavBanner({super.key, required this.nav});
  final NavState nav;

  @override
  Widget build(BuildContext context) {
    final step = nav.nextStep;
    Widget content;

    if (nav.loading) {
      content = const Row(children: [
        SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
              strokeWidth: 2, color: LuxoraColors.champagne),
        ),
        SizedBox(width: 12),
        Text("Calcul de l'itinéraire…", style: TextStyle(color: Colors.white)),
      ]);
    } else if (nav.failed) {
      content = const Text('Itinéraire indisponible, nouvelle tentative…',
          style: TextStyle(color: Colors.white));
    } else {
      content = Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
              color: LuxoraColors.champagne, shape: BoxShape.circle),
          child: Icon(
            nav.arrived
                ? Icons.flag_rounded
                : maneuverIcon(step?.type ?? '', step?.modifier),
            color: LuxoraColors.obsidian,
            size: 30,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                nav.arrived ? 'Vous êtes arrivé' : nav.nextStepText,
                style: const TextStyle(
                    color: LuxoraColors.champagne,
                    fontSize: 22,
                    fontWeight: FontWeight.w600),
              ),
              if (nav.rerouting)
                const Text('Recalcul de l\'itinéraire…',
                    style: TextStyle(color: Colors.white70, fontSize: 13))
              else if (step != null && step.instruction.isNotEmpty)
                Text(step.instruction,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 14)),
            ],
          ),
        ),
      ]);
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LuxoraColors.obsidian.withOpacity(0.94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: LuxoraColors.champagne.withOpacity(0.5)),
      ),
      child: content,
    );
  }
}
