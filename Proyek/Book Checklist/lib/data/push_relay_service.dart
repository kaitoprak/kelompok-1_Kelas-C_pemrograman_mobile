import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:http/http.dart' as http;

/// Calls the external push-server relay (e.g., Vercel serverless function) to
/// send an FCM push notification when a user follows another user.
class PushRelayService {
  PushRelayService({
    String? baseUrl,
    http.Client? client,
    Future<String?> Function()? getIdToken,
  }) : _baseUrl = (baseUrl ?? _envBaseUrl).trim(),
       _client = client ?? http.Client(),
       _getIdToken = getIdToken ?? _defaultGetIdToken;

  static const _envBaseUrl = String.fromEnvironment('PUSH_SERVER_URL');
  static const _timeout = Duration(seconds: 8);

  final String _baseUrl;
  final http.Client _client;
  final Future<String?> Function() _getIdToken;

  bool get isConfigured => _baseUrl.isNotEmpty;

  static Future<String?> _defaultGetIdToken() async {
    if (Firebase.apps.isEmpty) return null;
    try {
      return await FirebaseAuth.instance.currentUser?.getIdToken();
    } catch (_) {
      return null;
    }
  }

  /// Requests the push server to notify [followeeId] that the signed-in user
  /// just followed them. Returns `true` when the server acknowledged the call.
  Future<bool> notifyFollow(String followeeId) async {
    if (!isConfigured || followeeId.trim().isEmpty) return false;
    final idToken = await _getIdToken();
    if (idToken == null || idToken.isEmpty) return false;

    final normalizedBase = _baseUrl.endsWith('/')
        ? _baseUrl.substring(0, _baseUrl.length - 1)
        : _baseUrl;
    final uri = Uri.parse('$normalizedBase/api/notify-follow');

    try {
      final response = await _client
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer $idToken',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'followeeId': followeeId}),
          )
          .timeout(_timeout);
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      // Never break the follow UX if the push relay is unreachable.
      return false;
    }
  }

  void dispose() {
    _client.close();
  }
}
