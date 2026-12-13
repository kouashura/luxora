import 'package:flutter/material.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../providers/navigation_controller.dart';

/// Bandeau de guidage : prochaine manœuvre, distance, recalcul en cours.
class NavBanner extends StatelessWidget {
  const NavBanner({super.key, required this.nav});
  final NavState nav;

  @override
  Widget build(BuildContext context) {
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
      final step = nav.nextStep;
      IconData icon;
      String title;
      String? sub;
      if (nav.arrived) {
        icon = Icons.flag_rounded;
        title = 'Vous êtes arrivé';
      } else if (nav.rerouting || nav.offRoute) {
        icon = Icons.alt_route_rounded;
        title = 'Recalcul…';
        sub = 'Nous cherchons le meilleur chemin vers la destination.';
      } else if (nav.nearEnd) {
        icon = Icons.flag_rounded;
        title = 'Destination à ${nav.straightText}';
        sub = 'Le point exact est tout proche.';
      } else {
        icon = maneuverIcon(step?.type ?? '', step?.modifier);
        title = nav.nextStepText;
        sub = (step != null && step.instruction.isNotEmpty)
            ? step.instruction
            : null;
      }
      content = Row(children: [
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
              color: LuxoraColors.champagne, shape: BoxShape.circle),
          child: Icon(icon, color: LuxoraColors.obsidian, size: 30),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                    color: LuxoraColors.champagne,
                    fontSize: 22,
                    fontWeight: FontWeight.w600),
              ),
              if (sub != null)
                Text(sub,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 14)),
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
