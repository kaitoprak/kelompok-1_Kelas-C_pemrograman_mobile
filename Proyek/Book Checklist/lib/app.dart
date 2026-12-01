import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_theme.dart';
import 'domain/app_notification.dart';
import 'domain/media_entry.dart';
import 'features/edit_entry_screen.dart';
import 'features/entry_detail_screen.dart';
import 'features/home_screen.dart';
import 'features/library_screen.dart';
import 'features/notifications_screen.dart';
import 'features/profile_screen.dart';
import 'features/search_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/auth_screen.dart';
import 'features/social/user_profile_screen.dart';
import 'providers/app_providers.dart';
import 'providers/notification_providers.dart';
import 'providers/social_providers.dart';

GoRouter _createRouter() => GoRouter(
  initialLocation: '/home',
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
      builder: (context, state) => EditEntryScreen(
        type: MediaType.values.byName(state.pathParameters['type']!),
        entry: state.extra as MediaEntry?,
      ),
    ),
    GoRoute(
      path: '/entry/:id',
      builder: (context, state) =>
          EntryDetailScreen(id: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/search',
      builder: (context, state) {
        final preset = ShelfPresetFilter.values
            .asNameMap()[state.uri.queryParameters['preset']];
        return SearchScreen(
          initialScope: SearchScope.values
              .asNameMap()[state.uri.queryParameters['scope']],
          initialPreset: preset,
          autofocus:
              preset == null &&
              state.uri.queryParameters['autofocus'] != 'false',
        );
      },
    ),
    GoRoute(
      path: '/notifications',
      builder: (context, state) => const NotificationsScreen(),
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
                    'Could not check your sign-in status: $error',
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
              : _SignedInApp(
                  key: ValueKey(user.uid),
                  uid: user.uid,
                  mode: mode,
                ),
        );
  }
}

class _SignedInApp extends ConsumerStatefulWidget {
  const _SignedInApp({super.key, required this.uid, required this.mode});

  final String uid;
  final ThemeMode mode;

  @override
  ConsumerState<_SignedInApp> createState() => _SignedInAppState();
}

class _SignedInAppState extends ConsumerState<_SignedInApp> {
  late final GoRouter _router = _createRouter();
  StreamSubscription<List<String>>? _followersSub;
  Set<String>? _seenFollowerIds;

  @override
  void initState() {
    super.initState();
    unawaited(_setupNotifications());
  }

  Future<void> _setupNotifications() async {
    final pushService = ref.read(pushNotificationServiceProvider);
    await pushService.initializePush(
      onIncoming: (notification) {
        if (!mounted) return;
        unawaited(
          ref
              .read(notificationsProvider.notifier)
              .addNotification(notification, showPopup: false),
        );
      },
      onNavigate: (route) {
        if (!mounted) return;
        _router.push(route);
      },
    );

    if (!mounted) return;
    try {
      await pushService.syncDeviceToken(
        uid: widget.uid,
        firestore: ref.read(firebaseFirestoreProvider),
      );
    } catch (_) {
      // Ignore in tests or when Firestore is unavailable.
    }

    if (!mounted) return;
    final store = ref.read(notificationStoreProvider);
    _seenFollowerIds = await store.loadSeenFollowers(widget.uid);
    if (!mounted) return;

    try {
      final socialRepo = ref.read(socialRepositoryProvider);
      _followersSub = socialRepo
          .watchFollowerIds(widget.uid)
          .listen(
            (followerIds) {
              unawaited(_handleFollowersSnapshot(followerIds));
            },
            onError: (_) {
              // Ignore stream errors when offline or unconfigured in tests.
            },
          );
    } catch (_) {
      // Ignore if social repository is unavailable.
    }
  }

  Future<void> _handleFollowersSnapshot(List<String> followerIds) async {
    if (!mounted) return;
    final currentSet = followerIds.toSet();
    final store = ref.read(notificationStoreProvider);

    // First time ever on this device: seed existing followers without flooding.
    if (_seenFollowerIds == null) {
      _seenFollowerIds = currentSet;
      await store.saveSeenFollowers(widget.uid, currentSet);
      return;
    }

    final newFollowerIds = currentSet.difference(_seenFollowerIds!);
    if (newFollowerIds.isEmpty) {
      if (_seenFollowerIds!.length != currentSet.length) {
        _seenFollowerIds = currentSet;
        await store.saveSeenFollowers(widget.uid, currentSet);
      }
      return;
    }

    _seenFollowerIds = currentSet;
    await store.saveSeenFollowers(widget.uid, currentSet);

    final socialRepo = ref.read(socialRepositoryProvider);
    for (final followerId in newFollowerIds) {
      if (!mounted) return;
      String title = 'New follower';
      String body = 'Someone started following your shelf.';
      try {
        final profile = await socialRepo.profile(followerId);
        if (profile != null) {
          title = '${profile.displayName} followed you';
          body = '${profile.handle} is now following your public shelf.';
        }
      } catch (_) {
        // Fallback to generic text if profile lookup fails.
      }
      if (!mounted) return;
      await ref
          .read(notificationsProvider.notifier)
          .addNotification(
            AppNotification(
              id: 'follower_${widget.uid}_$followerId',
              title: title,
              body: body,
              kind: NotificationKind.follower,
              createdAt: DateTime.now(),
              route: '/user/$followerId',
            ),
            showPopup: true,
          );
    }
  }

  @override
  void dispose() {
    unawaited(_followersSub?.cancel());
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'MyShelf',
    debugShowCheckedModeBanner: false,
    theme: shelfTheme(Brightness.light),
    darkTheme: shelfTheme(Brightness.dark),
    themeMode: widget.mode,
    routerConfig: _router,
  );
}
