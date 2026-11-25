import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_shelf/data/push_notification_service.dart';

void main() {
  group('PushNotificationService.routeFor', () {
    String? route(Object? value) =>
        PushNotificationService.routeFor({'route': value});

    test('accepts the app screens a notification may open', () {
      expect(route('/home'), '/home');
      expect(route('/books'), '/books');
      expect(route('/profile'), '/profile');
      expect(route('/entry/abc123'), '/entry/abc123');
      expect(route('/user/uid42'), '/user/uid42');
      expect(route('/user/uid42/followers'), '/user/uid42/followers');
      expect(route(' /search '), '/search');
    });

    test('rejects missing, unknown or external routes', () {
      expect(PushNotificationService.routeFor({}), isNull);
      expect(route(42), isNull);
      expect(route(''), isNull);
      expect(route('/'), isNull);
      expect(route('/admin'), isNull);
      expect(route('/entry'), isNull);
      expect(route('/entry/new'), isNull);
      expect(route('/entry//x'), isNull);
      expect(route('/user/uid42/settings'), isNull);
      expect(route('https://evil.example/home'), isNull);
      expect(route('//evil.example/home'), isNull);
    });
  });

  test('push is unsupported on web and desktop platforms', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final registration = await PushNotificationService().register('uid');

    expect(registration.status, PushStatus.unsupported);
    expect(registration.token, isNull);
  });

  test(
    'register reports unavailable instead of throwing without Firebase',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final registration = await PushNotificationService().register('uid');

      expect(registration.status, PushStatus.unavailable);
      expect(registration.error, isNotNull);
    },
  );
}
