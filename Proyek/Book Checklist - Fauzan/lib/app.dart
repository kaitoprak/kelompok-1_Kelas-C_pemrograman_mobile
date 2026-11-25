import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_theme.dart';
import 'core/utils/error_messages.dart';
import 'domain/media_entry.dart';
import 'features/edit_entry_screen.dart';
import 'features/entry_detail_screen.dart';
import 'features/home_screen.dart';
import 'features/library_screen.dart';
import 'features/profile_screen.dart';
import 'features/search_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/account/account_widgets.dart';
import 'features/auth_screen.dart';
import 'features/push_route_listener.dart';
import 'features/social/user_profile_screen.dart';
import 'providers/app_providers.dart';

final _router = GoRouter(
  initialLocation: '/home',
  // An unknown or malformed link (typed URL on the web, old notification)
  // shows a friendly page instead of an exception.
  errorBuilder: (context, state) => const _NotFoundScreen(),
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          AppShell(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/books',
              builder: (context, state) =>
                  const LibraryScreen(type: MediaType.book),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/movies',
              builder: (context, state) =>
                  const LibraryScreen(type: MediaType.movie),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/series',
              builder: (context, state) =>
                  const LibraryScreen(type: MediaType.series),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/entry/new/:type',
      builder: (context, state) {
        final type = MediaType.values.asNameMap()[state.pathParameters['type']];
        if (type == null) return const _NotFoundScreen();
        final extra = state.extra;
        return EditEntryScreen(
          type: type,
          entry: extra is MediaEntry ? extra : null,
        );
      },
    ),
    GoRoute(
      path: '/entry/:id',
      builder: (context, state) =>
          EntryDetailScreen(id: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/search',
      builder: (context, state) => SearchScreen(
        initialScope: SearchScope.values
            .asNameMap()[state.uri.queryParameters['scope']],
      ),
    ),
    GoRoute(
      path: '/user/:uid',
      builder: (context, state) =>
          UserProfileScreen(uid: state.pathParameters['uid']!),
      routes: [
        GoRoute(
          path: 'followers',
          builder: (context, state) => FollowListScreen(
            uid: state.pathParameters['uid']!,
            kind: FollowListKind.followers,
          ),
        ),
        GoRoute(
          path: 'following',
          builder: (context, state) => FollowListScreen(
            uid: state.pathParameters['uid']!,
            kind: FollowListKind.following,
          ),
        ),
      ],
    ),
  ],
);

class MyShelfApp extends ConsumerWidget {
  const MyShelfApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // After signing out, the next account starts on Home instead of the
    // previous account's last screen (the router outlives the session).
    ref.listen(authStateProvider, (previous, next) {
      if (previous?.asData?.value != null && next.asData?.value == null) {
        _router.go('/home');
      }
    });
    final mode = ref.watch(themeModeProvider).asData?.value ?? ThemeMode.dark;
    return ref
        .watch(authStateProvider)
        .when(
          loading: () => MaterialApp(
            title: 'MyShelf',
            theme: shelfTheme(Brightness.light),
            darkTheme: shelfTheme(Brightness.dark),
            themeMode: mode,
            home: const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
          ),
          error: (error, stack) => MaterialApp(
            title: 'MyShelf',
            theme: shelfTheme(Brightness.light),
            darkTheme: shelfTheme(Brightness.dark),
            themeMode: mode,
            home: Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not check your sign-in status. '
                    '${friendlyErrorMessage(error)}',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          data: (user) => user == null
              ? MaterialApp(
                  title: 'MyShelf',
                  debugShowCheckedModeBanner: false,
                  theme: shelfTheme(Brightness.light),
                  darkTheme: shelfTheme(Brightness.dark),
                  themeMode: mode,
                  home: const AuthScreen(),
                )
              : MaterialApp.router(
                  title: 'MyShelf',
                  debugShowCheckedModeBanner: false,
                  theme: shelfTheme(Brightness.light),
                  darkTheme: shelfTheme(Brightness.dark),
                  themeMode: mode,
                  routerConfig: _router,
                  builder: (context, child) => EmailVerificationRefresher(
                    child: PushRouteListener(
                      onOpenRoute: _router.push,
                      child: child ?? const SizedBox(),
                    ),
                  ),
                ),
        );
  }
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Not found')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.explore_off_outlined, size: 44),
            const SizedBox(height: 16),
            const Text(
              'This page does not exist.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.go('/home'),
              child: const Text('Go to Home'),
            ),
          ],
        ),
      ),
    ),
  );
}
