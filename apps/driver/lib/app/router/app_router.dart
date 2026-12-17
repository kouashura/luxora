import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features_driver/bookings/presentation/pages/booking_detail_page.dart';
import '../../features_driver/bookings/presentation/pages/driver_bookings_page.dart';
import '../../features_driver/driver_auth/presentation/pages/driver_otp_page.dart';
import '../../features_driver/driver_auth/presentation/pages/driver_kyc_page.dart';
import '../../features_driver/driver_auth/presentation/pages/driver_disabled_page.dart';
import '../../features_driver/driver_auth/presentation/pages/driver_onboarding_page.dart';
import '../../features_driver/driver_auth/presentation/providers/driver_gate.dart';
import '../../features_driver/driver_auth/presentation/pages/driver_pending_page.dart';
import '../../features_driver/driver_auth/presentation/pages/driver_phone_page.dart';
import '../../features_driver/driver_auth/presentation/pages/driver_welcome_page.dart';
import '../../features_driver/driver_home/presentation/pages/driver_home_page.dart';
import '../../features_driver/active_ride/presentation/pages/active_ride_page.dart';
import '../../features_driver/active_ride/presentation/pages/ride_completed_page.dart';
import '../../features_driver/driver_profile/presentation/pages/driver_documents_page.dart';
import '../../features_driver/driver_profile/presentation/pages/driver_edit_profile_page.dart';
import '../../features_driver/driver_profile/presentation/pages/driver_language_page.dart';
import '../../features_driver/driver_profile/presentation/pages/driver_notifications_page.dart';
import '../../features_driver/driver_profile/presentation/pages/driver_profile_page.dart';
import '../../features_driver/driver_profile/presentation/pages/driver_schedule_page.dart';
import '../../features_driver/stats/presentation/pages/driver_stats_page.dart';
import '../../features_driver/support/presentation/pages/driver_support_page.dart';
import '../../features_driver/support/presentation/pages/report_incident_page.dart';
import '../../features_driver/support/presentation/pages/support_chat_page.dart';
import '../../features_driver/driver_profile/presentation/pages/driver_vehicle_page.dart';
import '../../features_driver/wallet/presentation/pages/recharge_page.dart';
import '../../features_driver/wallet/presentation/pages/wallet_page.dart';
import 'route_names.dart';
import 'shell/driver_shell.dart';
import 'package:luxora_driver/features/safety/presentation/pages/sos_page.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: RouteNames.welcome,
    refreshListenable: _StageNotifier(ref),
    redirect: (context, state) {
      final stage = ref.read(driverStageProvider);
      final loc = state.matchedLocation;
      const entry = {
        RouteNames.welcome,
        RouteNames.phoneEntry,
        RouteNames.otpVerification,
        '/',
      };
      switch (stage) {
        case DriverStage.unknown:
          return null;
        case DriverStage.signedOut:
          return entry.contains(loc) ? null : RouteNames.welcome;
        case DriverStage.disabled:
          return loc == RouteNames.driverDisabled
              ? null
              : RouteNames.driverDisabled;
        case DriverStage.onboarding:
          return loc == RouteNames.driverOnboarding
              ? null
              : RouteNames.driverOnboarding;
        case DriverStage.kyc:
          return (loc == RouteNames.driverKyc ||
                  loc == RouteNames.driverOnboarding)
              ? null
              : RouteNames.driverKyc;
        case DriverStage.pending:
          return (loc == RouteNames.driverPending ||
                  loc == RouteNames.driverKyc ||
                  loc == RouteNames.driverOnboarding)
              ? null
              : RouteNames.driverPending;
        case DriverStage.approved:
          const pre = {
            ...entry,
            RouteNames.driverKyc,
            RouteNames.driverPending,
            RouteNames.driverOnboarding,
          };
          return pre.contains(loc) ? RouteNames.driverHome : null;
      }
    },
    routes: [
      // Racine → redirige vers welcome
      GoRoute(
        path: '/',
        redirect: (_, __) => RouteNames.welcome,
      ),

      // Onboarding
      GoRoute(
        path: RouteNames.welcome,
        name: 'welcome',
        builder: (_, __) => const DriverWelcomePage(),
      ),

      // Auth
      GoRoute(
        path: RouteNames.phoneEntry,
        name: 'phoneEntry',
        builder: (_, __) => const DriverPhonePage(),
      ),
      GoRoute(
        path: RouteNames.otpVerification,
        name: 'otpVerification',
        builder: (_, __) => const DriverOtpPage(),
      ),
      GoRoute(
        path: RouteNames.driverKyc,
        name: 'driverKyc',
        builder: (_, __) => const DriverKycPage(),
      ),
      GoRoute(
        path: RouteNames.driverOnboarding,
        name: 'driverOnboarding',
        builder: (_, __) => const DriverOnboardingPage(),
      ),
      GoRoute(
        path: RouteNames.driverDisabled,
        name: 'driverDisabled',
        builder: (_, __) => const DriverDisabledPage(),
      ),
      GoRoute(
        path: RouteNames.driverPending,
        name: 'driverPending',
        builder: (_, __) => const DriverPendingPage(),
      ),

      // Écran de fin de course (plein écran, hors shell)
      GoRoute(
        path: RouteNames.sos,
        name: 'sos',
        builder: (context, state) => const SosPage(),
      ),
      GoRoute(
        path: RouteNames.rideCompleted,
        name: 'rideCompleted',
        builder: (context, state) {
          final bookingId = state.uri.queryParameters['bookingId'];
          if (bookingId == null || bookingId.isEmpty) {
            return const SizedBox.shrink();
          }
          return RideCompletedPage(bookingId: bookingId);
        },
      ),

      // Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return DriverShell(
            currentIndex: navigationShell.currentIndex,
            child: navigationShell,
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.driverHome,
                name: 'driverHome',
                builder: (_, __) => const DriverHomePage(),
                routes: [
                  GoRoute(
                    path: 'ride/active',
                    name: 'activeRide',
                    builder: (_, __) => const ActiveRidePage(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.bookings,
                name: 'bookings',
                builder: (_, __) => const DriverBookingsPage(),
                routes: [
                  GoRoute(
                    path: ':bookingId',
                    name: 'bookingDetail',
                    builder: (context, state) => BookingDetailPage(
                      bookingId: state.pathParameters['bookingId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.wallet,
                name: 'wallet',
                builder: (_, __) => const WalletPage(),
                routes: [
                  GoRoute(
                    path: 'recharge',
                    name: 'recharge',
                    builder: (_, __) => const RechargePage(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.driverProfile,
                name: 'driverProfile',
                builder: (_, __) => const DriverProfilePage(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    name: 'editProfile',
                    builder: (_, __) => const DriverEditProfilePage(),
                  ),
                  GoRoute(
                    path: 'vehicle',
                    name: 'vehicle',
                    builder: (_, __) => const DriverVehiclePage(),
                  ),
                  GoRoute(
                    path: 'documents',
                    name: 'documents',
                    builder: (_, __) => const DriverDocumentsPage(),
                  ),
                  GoRoute(
                    path: 'notifications',
                    name: 'notifications',
                    builder: (_, __) => const DriverNotificationsPage(),
                  ),
                  GoRoute(
                    path: 'language',
                    name: 'language',
                    builder: (_, __) => const DriverLanguagePage(),
                  ),
                  GoRoute(
                    path: 'schedule',
                    name: 'schedule',
                    builder: (_, __) => const DriverSchedulePage(),
                  ),
                  GoRoute(
                    path: 'stats',
                    name: 'driverStats',
                    builder: (_, __) => const DriverStatsPage(),
                  ),
                  GoRoute(
                    path: 'support',
                    name: 'support',
                    builder: (_, __) => const DriverSupportPage(),
                    routes: [
                      GoRoute(
                        path: 'chat',
                        name: 'supportChat',
                        builder: (_, __) => const SupportChatPage(),
                      ),
                      GoRoute(
                        path: 'report-incident',
                        name: 'reportIncident',
                        builder: (_, __) => const ReportIncidentPage(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _StageNotifier extends ChangeNotifier {
  _StageNotifier(Ref ref) {
    ref.listen(driverStageProvider, (_, __) => notifyListeners());
  }
}
