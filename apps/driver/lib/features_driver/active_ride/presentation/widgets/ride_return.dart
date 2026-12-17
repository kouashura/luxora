import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../design_system/foundations/colors/luxora_colors.dart';
import '../providers/active_ride_provider.dart';

/// Pendant une course : pas d'onglets sur l'écran de course,
/// et retour sur cet écran si le chauffeur l'a quitté.
class RideReturnScaffold extends ConsumerStatefulWidget {
  const RideReturnScaffold({super.key, required this.body, required this.navBar});

  final Widget body;
  final Widget navBar;

  @override
  ConsumerState<RideReturnScaffold> createState() => _RideReturnScaffoldState();
}

class _RideReturnScaffoldState extends ConsumerState<RideReturnScaffold>
    with WidgetsBindingObserver {
  String? _openedFor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (ref.read(activeRideProvider).valueOrNull != null) _open();
  }

  bool get _onRide =>
      GoRouterState.of(context).uri.path.contains('ride/active');

  void _open() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _onRide) return;
      context.goNamed('activeRide');
    });
  }

  @override
  Widget build(BuildContext context) {
    final ride = ref.watch(activeRideProvider).valueOrNull;
    final onRide = _onRide;

    // Ouverture automatique une fois par course (et au redémarrage).
    if (ride != null && ride.bookingId != _openedFor) {
      _openedFor = ride.bookingId;
      _open();
    }

    Widget? bottom = widget.navBar;
    if (ride != null && onRide) {
      bottom = null;
    } else if (ride != null) {
      bottom = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: LuxoraColors.champagne,
            child: InkWell(
              onTap: _open,
              child: const SizedBox(
                height: 52,
                width: double.infinity,
                child: Center(
                  child: Text(
                    'Course en cours, revenir',
                    style: TextStyle(
                      color: LuxoraColors.obsidian,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
          widget.navBar,
        ],
      );
    }

    return Scaffold(
      backgroundColor: LuxoraColors.obsidian,
      body: widget.body,
      bottomNavigationBar: bottom,
    );
  }
}
