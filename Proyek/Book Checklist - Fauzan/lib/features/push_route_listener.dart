import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/push_notification_service.dart';
import '../providers/app_providers.dart';

/// Keeps push notifications registered while a user is signed in, and opens
/// the screen a tapped notification points to.
class PushRouteListener extends ConsumerStatefulWidget {
  const PushRouteListener({
    super.key,
    required this.onOpenRoute,
    required this.child,
  });

  final void Function(String route) onOpenRoute;
  final Widget child;

  @override
  ConsumerState<PushRouteListener> createState() => _PushRouteListenerState();
}

class _PushRouteListenerState extends ConsumerState<PushRouteListener> {
  late final PushNotificationService _service;

  @override
  void initState() {
    super.initState();
    _service = ref.read(pushNotificationServiceProvider);
    _service.pendingRoute.addListener(_handlePendingRoute);
    // Taps on local notifications (foreground pushes, daily reminder),
    // whether or not push registration succeeds.
    unawaited(_service.startLocalTapRouting());
    // A notification that launched the app may already be waiting.
    WidgetsBinding.instance.addPostFrameCallback((_) => _handlePendingRoute());
  }

  @override
  void dispose() {
    _service.pendingRoute.removeListener(_handlePendingRoute);
    super.dispose();
  }

  void _handlePendingRoute() {
    final route = _service.pendingRoute.value;
    if (route == null || !mounted) return;
    _service.pendingRoute.value = null;
    widget.onOpenRoute(route);
  }

  @override
  Widget build(BuildContext context) {
    // Watching starts the registration and keeps it alive.
    ref.watch(pushRegistrationProvider);
    return widget.child;
  }
}
