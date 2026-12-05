import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../features/ahead/ahead_screen.dart';
import '../features/meeting/meeting_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/pattern/pattern_screen.dart';
import '../features/patterns/patterns_screen.dart';
import '../features/people/people_screen.dart';
import '../features/person/person_screen.dart';
import '../features/search/search_screen.dart';
import '../features/sees/sees_screen.dart';
import '../features/sees/set_aside_screen.dart';
import '../features/thread/thread_screen.dart';
import '../features/threads/threads_screen.dart';
import '../features/today/today_screen.dart';
import 'shell.dart';

GoRouter buildMemoryRouter({String? initialLocation}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>();
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation ?? '/today',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MemoryShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                builder: (context, state) => const TodayScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/threads',
                builder: (context, state) => const ThreadsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/people',
                builder: (context, state) => const PeopleScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ahead',
                builder: (context, state) => const AheadScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/thread/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return ThreadScreen(threadId: id);
        },
      ),
      GoRoute(
        path: '/meeting/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return MeetingScreen(threadId: id);
        },
      ),
      GoRoute(
        path: '/person/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return PersonScreen(personId: id);
        },
      ),
      GoRoute(
        path: '/sees',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SeesScreen(),
      ),
      GoRoute(
        path: '/set-aside',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SetAsideScreen(),
      ),
      GoRoute(
        path: '/patterns',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const PatternsScreen(),
      ),
      GoRoute(
        path: '/pattern/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return PatternScreen(seriesId: id);
        },
      ),
      GoRoute(
        path: '/search',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final step =
              int.tryParse(state.uri.queryParameters['step'] ?? '1') ?? 1;
          return OnboardingScreen(initialStep: step);
        },
      ),
    ],
  );
}
