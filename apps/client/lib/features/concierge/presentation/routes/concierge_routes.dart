import 'package:go_router/go_router.dart';

import '../../../../app/router/page_transitions.dart';
import '../../../../app/router/route_names.dart';
import '../pages/concierge_chat_page.dart';
import '../pages/concierge_page.dart';

abstract final class ConciergeRoutes {
  /// Routes dans le ShellBranch (onglet Concierge).
  /// Contient /concierge + /concierge/chat pour que push fonctionne.
  static List<RouteBase> get shellRoutes => [
        GoRoute(
          path: RouteNames.concierge,
          name: 'concierge',
          builder: (context, state) => const ConciergePage(),
          routes: [
            // Sous-route : /concierge/chat
            GoRoute(
              path: 'chat',
              name: 'conciergeChat',
              pageBuilder: (context, state) =>
                  LuxoraPageTransitions.slideRight(
                key: state.pageKey,
                child: const ConciergeChatPage(),
              ),
            ),
          ],
        ),
      ];

  /// Conservé pour compatibilité (ne plus utiliser dans app_router.dart).
  static List<RouteBase> get chatRoutes => const [];
}
