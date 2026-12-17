import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../design_system/foundations/spacing/luxora_spacing.dart';
import '../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../../../design_system/layouts/luxora_scaffold.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../providers/home_provider.dart';
import '../widgets/booking_hero_card.dart';
import '../widgets/concierge_banner.dart';
import '../widgets/greeting_header.dart';
import '../widgets/greeting_section.dart';
import '../widgets/offers_section.dart';
import '../widgets/recent_destinations.dart';
import '../widgets/recent_destinations_actions.dart';
import '../widgets/service_shortcuts.dart';
import '../widgets/active_ride_banner.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final greetingKey = ref.watch(greetingKeyProvider);
    final userName = ref.watch(userNameProvider);
    final initials = ref.watch(userInitialsProvider);
    final recent = (ref.watch(recentDestinationsProvider).valueOrNull ??
            const <RecentDestination>[])
        .take(3)
        .toList();

    return LuxoraScaffold(
        scrollable: false,
      applyPadding: false,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverAppBar(
            pinned: true,
            elevation: 0,
            scrolledUnderElevation: 0,
            backgroundColor: LuxoraColors.obsidian,
            surfaceTintColor: Colors.transparent,
            toolbarHeight: 64,
            titleSpacing: 24,
            title: GreetingHeader(initials: initials),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 20),
                GreetingSection(
                  greeting: resolveGreeting(l10n, greetingKey),
                  name: userName,
                ),
                const SizedBox(height: 32),

                const ActiveRideBanner(),
                BookingHeroCard(
                  overline: l10n.homeBookingOverline,
                  title: l10n.homeBookingTitle,
                  subtitle: l10n.homeBookingSubtitle,
                  ctaLabel: l10n.homeBookingCta,
                  onTap: () => context.push(RouteNames.destinationEntry),
                ),

                const SizedBox(height: LuxoraSpacing.sectionGap),

                const OffersSection(),

                // ─── Services ──────────────────────────
                _SectionTitle(label: l10n.homeSectionServices),
                const SizedBox(height: 16),
                ServiceShortcuts(
                  shortcuts: [
                    ServiceShortcut(
                      label: l10n.serviceConcierge,
                      icon: Icons.support_agent_outlined,
                      onTap: () => context.push(RouteNames.conciergeChat),
                    ),
                    ServiceShortcut(
                      label: l10n.serviceFleet,
                      icon: Icons.directions_car_filled_outlined,
                      onTap: () => context.push(RouteNames.fleetCatalog),
                    ),
                    ServiceShortcut(
                      label: l10n.serviceFavorites,
                      icon: Icons.star_outline_rounded,
                      onTap: () => context.push(RouteNames.favoriteDrivers),
                    ),
                    ServiceShortcut(
                      label: l10n.serviceSafety,
                      icon: Icons.shield_outlined,
                      onTap: () => context.push(RouteNames.sos),
                    ),
                  ],
                ),

                const SizedBox(height: LuxoraSpacing.sectionGap),

                ConciergeBanner(
                  message: l10n.homeConciergeAvailable,
                  onTap: () => context.push(RouteNames.conciergeChat),
                ),

                const SizedBox(height: LuxoraSpacing.sectionGap),

                _SectionTitle(
                  label: l10n.homeSectionRecent,
                  action: l10n.homeSeeAll,
                  onAction: () => showAllRecentDestinations(context, ref),
                ),
                const SizedBox(height: 16),
                RecentDestinations(
                  destinations: recent,
                  onTap: (d) => useRecentDestination(context, ref, d),
                ),

                const SizedBox(height: LuxoraSpacing.sectionGap),

                Center(
                  child: Text(
                    l10n.homeFooter,
                    style: LuxoraTextStyles.caption.copyWith(
                      fontSize: 10,
                      color: LuxoraColors.textTertiary,
                    ),
                  ),
                ),

                const SizedBox(height: 40),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.label, this.action, this.onAction});

  final String label;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          label.toUpperCase(),
          style: LuxoraTextStyles.overline.copyWith(
            fontSize: 10,
            letterSpacing: 2.4,
            color: LuxoraColors.textSecondary,
          ),
        ),
        const Spacer(),
        if (action != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              action!,
              style: LuxoraTextStyles.labelMedium.copyWith(
                fontSize: 12,
                color: LuxoraColors.champagne,
              ),
            ),
          ),
      ],
    );
  }
}
