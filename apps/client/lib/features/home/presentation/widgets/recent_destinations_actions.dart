import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../booking/presentation/providers/booking_provider.dart';
import '../providers/home_provider.dart';
import 'recent_destinations.dart';

/// Reprend un lieu récent comme destination et ouvre l'écran de destination.
void useRecentDestination(
    BuildContext context, WidgetRef ref, RecentDestination d) {
  ref.read(bookingProvider.notifier).setDestination(d.address);
  context.push(RouteNames.destinationEntry);
}

/// Feuille « Voir tout » : toutes les destinations récentes du client.
void showAllRecentDestinations(BuildContext context, WidgetRef ref) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetCtx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (_, scroll) => Consumer(
        builder: (_, sheetRef, __) {
          final list = sheetRef.watch(recentDestinationsProvider).valueOrNull ??
              const <RecentDestination>[];
          return ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              Text(
                'Vos destinations',
                style: LuxoraTextStyles.displayMedium.copyWith(fontSize: 22),
              ),
              const SizedBox(height: 16),
              RecentDestinations(
                destinations: list,
                onTap: (d) {
                  Navigator.of(sheetCtx).pop();
                  useRecentDestination(context, ref, d);
                },
              ),
            ],
          );
        },
      ),
    ),
  );
}
