import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'data/auth_repository.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/events/event_detail_screen.dart';
import 'features/events/event_form_screen.dart';
import 'features/events/group_events_screen.dart';
import 'features/groups/groups_screen.dart';
import 'features/profile/profile_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  // Notifica a go_router cada vez que cambia el estado de autenticación
  // para que reevalúe `redirect`.
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final loc = state.matchedLocation;

      // Aún se está restaurando la sesión guardada.
      if (!auth.hasValue && !auth.hasError) {
        return loc == '/splash' ? null : '/splash';
      }

      final loggedIn = auth.value != null;
      if (!loggedIn) return loc == '/login' ? null : '/login';
      if (loc == '/login' || loc == '/splash') return '/groups';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(
        path: '/groups',
        builder: (_, _) => const GroupsScreen(),
        routes: [
          GoRoute(
            path: ':groupId',
            builder: (_, state) =>
                GroupEventsScreen(groupId: state.pathParameters['groupId']!),
            routes: [
              // Debe ir antes de 'events/:eventId' para que "new" no se
              // interprete como un id.
              GoRoute(
                path: 'events/new',
                builder: (_, state) =>
                    EventFormScreen(groupId: state.pathParameters['groupId']!),
              ),
              GoRoute(
                path: 'events/:eventId',
                builder: (_, state) => EventDetailScreen(
                  groupId: state.pathParameters['groupId']!,
                  eventId: state.pathParameters['eventId']!,
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, state) => EventFormScreen(
                      groupId: state.pathParameters['groupId']!,
                      eventId: state.pathParameters['eventId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
