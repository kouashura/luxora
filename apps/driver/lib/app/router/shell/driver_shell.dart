import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../features_driver/active_ride/presentation/widgets/ride_return.dart';

import '../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../design_system/foundations/typography/luxora_text_styles.dart';

/// Shell principal de l'app chauffeur.
class DriverShell extends StatelessWidget {
  const DriverShell({
    super.key,
    required this.currentIndex,
    required this.child,
  });

  final int currentIndex;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RideReturnScaffold(
      body: child,
      navBar: Container(
        decoration: const BoxDecoration(
          color: LuxoraColors.graphite,
          border: Border(
            top: BorderSide(color: LuxoraColors.divider, width: 0.5),
          ),
        ),
        child: SafeArea(
          top: false,
          bottom: true,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                _DriverNavItem(
                  icon: Icons.dashboard_outlined,
                  activeIcon: Icons.dashboard_rounded,
                  label: 'Accueil',
                  isActive: currentIndex == 0,
                  onTap: () => _onTap(context, 0),
                ),
                _DriverNavItem(
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long_rounded,
                  label: 'Courses',
                  isActive: currentIndex == 1,
                  onTap: () => _onTap(context, 1),
                ),
                _DriverNavItem(
                  icon: Icons.account_balance_wallet_outlined,
                  activeIcon: Icons.account_balance_wallet_rounded,
                  label: 'Portefeuille',
                  isActive: currentIndex == 2,
                  onTap: () => _onTap(context, 2),
                ),
                _DriverNavItem(
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: 'Profil',
                  isActive: currentIndex == 3,
                  onTap: () => _onTap(context, 3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _onTap(BuildContext context, int index) {
    // ignore: avoid_print
    print('🟢 [Shell] Tap index=$index');

    // Routes du shell (ordre = index des branches)
    const routes = [
      '/home',
      '/bookings',
      '/wallet',
      '/profile',
    ];

    // Utilise context.go() au lieu de goBranch()
    // → évite le bug 'shellState != null'
    context.go(routes[index]);

    // ignore: avoid_print
    print('🟢 [Shell] go(${routes[index]}) OK');
  }
}

class _DriverNavItem extends StatelessWidget {
  const _DriverNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color =
        isActive ? LuxoraColors.champagne : LuxoraColors.textTertiary;

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isActive ? activeIcon : icon,
                  size: 22,
                  color: color,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: LuxoraTextStyles.caption.copyWith(
                    fontSize: 10,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
