import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_options.dart';
import '../models/notification_reminder.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'notification_manager.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

class PushNotificationService implements NotificationRemoteSync {
  static const _deviceIdKey = 'fcm_device_id_v1';
  static const _backendNotificationSource = 'backend_notification';

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final AuthService _auth;
  final ApiClient _api;
  final NotificationManager _manager;

  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  bool _started = false;

  PushNotificationService({
    required AuthService auth,
    required ApiClient api,
    required NotificationManager manager,
  }) : _auth = auth,
       _api = api,
       _manager = manager;

  Future<void> start() async {
    if (_started) return;
    _started = true;

    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      return;
    }

    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    await _registerCurrentToken();
    _tokenSubscription = _messaging.onTokenRefresh.listen(_registerToken);
    _foregroundSubscription = FirebaseMessaging.onMessage.listen(
      (message) => _handleRemoteMessage(message, emitForeground: true),
    );
    _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => _handleRemoteMessage(message, emitForeground: true),
    );

    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      await _handleRemoteMessage(initialMessage, emitForeground: false);
    }

    await syncNotificationCenter();
  }

  Future<void> stop() async {
    await _tokenSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
    _tokenSubscription = null;
    _foregroundSubscription = null;
    _openedSubscription = null;
    _started = false;
  }

  Future<void> syncNotificationCenter() async {
    if (!await _attachFirebaseAuthToken()) return;
    try {
      final response = await _api.get('/notifications');
      final rows =
          response is Map
              ? (response['notifications'] as List? ?? const [])
              : const [];
      for (final row in rows.whereType<Map>()) {
        final id = (row['id'] as num?)?.toInt();
        if (id == null) continue;
        await _manager.importRemoteNotification(
          remoteId: id,
          title: (row['title'] as String?) ?? 'Notification',
          message: row['body'] as String?,
          category: _categoryFromString(row['category'] as String?),
          readAt: _parseDate(row['read_at']),
          createdAt: _parseDate(row['created_at']),
        );
      }
    } catch (error) {
      debugPrint('Notification center sync failed: $error');
    }
  }

  Future<void> sendFamilyNotification({
    required String title,
    String? body,
    ReminderType category = ReminderType.general,
    String? sourceModule,
    int? sourceId,
    bool broadcast = true,
  }) async {
    if (!await _attachFirebaseAuthToken()) return;
    try {
      await _api.post('/notifications/send', {
        'title': title,
        'body': body,
        'category': category.name,
        'source_module': sourceModule,
        'source_id': sourceId,
        'broadcast': broadcast,
      });
      await syncNotificationCenter();
    } catch (error) {
      debugPrint('Push notification send failed: $error');
    }
  }

  @override
  Future<void> markRead(int remoteId) async {
    if (!await _attachFirebaseAuthToken()) return;
    try {
      await _api.patch('/notifications/$remoteId/read', {});
    } catch (error) {
      debugPrint('Remote notification mark-read failed: $error');
    }
  }

  @override
  Future<void> delete(int remoteId) async {
    if (!await _attachFirebaseAuthToken()) return;
    try {
      await _api.delete('/notifications/$remoteId');
    } catch (error) {
      debugPrint('Remote notification delete failed: $error');
    }
  }

  Future<void> _registerCurrentToken() async {
    try {
      final token = await _getToken();
      if (token != null) {
        await _registerToken(token);
      }
    } catch (error) {
      debugPrint('FCM token registration failed: $error');
    }
  }

  Future<String?> _getToken() {
    const vapidKey = String.fromEnvironment('FCM_VAPID_KEY');
    if (kIsWeb && vapidKey.isNotEmpty) {
      return _messaging.getToken(vapidKey: vapidKey);
    }
    return _messaging.getToken();
  }

  Future<void> _registerToken(String token) async {
    if (!await _attachFirebaseAuthToken()) return;
    await _api.post('/notifications/register-token', {
      'fcm_token': token,
      'device_id': await _deviceId(),
      'platform': _platformName(),
    });
  }

  Future<bool> _attachFirebaseAuthToken() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) return false;
    _api.setToken(token);
    return true;
  }

  Future<String> _deviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_deviceIdKey);
    if (existing != null) return existing;

    final id = 'device-${DateTime.now().microsecondsSinceEpoch}';
    await prefs.setString(_deviceIdKey, id);
    return id;
  }

  Future<void> _handleRemoteMessage(
    RemoteMessage message, {
    required bool emitForeground,
  }) async {
    final remoteId = int.tryParse(
      message.data['notification_id']?.toString() ?? '',
    );
    final title =
        message.notification?.title ??
        message.data['title']?.toString() ??
        'Family Hub';
    final body = message.notification?.body ?? message.data['body']?.toString();
    final category = _categoryFromString(message.data['category']?.toString());

    if (remoteId != null) {
      await _manager.importRemoteNotification(
        remoteId: remoteId,
        title: title,
        message: body,
        category: category,
        sourceModule: _backendNotificationSource,
        emitForeground: emitForeground,
      );
      return;
    }

    if (emitForeground) {
      await _manager.showImmediate(
        title: title,
        message: body,
        category: category,
        sourceModule: 'fcm',
      );
    }
  }

  ReminderType _categoryFromString(String? value) {
    return ReminderType.values.firstWhere(
      (type) => type.name == value,
      orElse: () => ReminderType.general,
    );
  }

  DateTime? _parseDate(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  String _platformName() {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform.name;
  }
}
