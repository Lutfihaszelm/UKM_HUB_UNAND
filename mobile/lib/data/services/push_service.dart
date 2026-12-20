import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import 'package:ukm_hub/data/repositories/notification_repository.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/data/services/notification_service.dart';

class PushService {
  PushService._();

  static final PushService instance = PushService._();

  final _notifications = NotificationService.instance;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  String? _fid;

  Future<void> start() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      await _cancel();
      _subscriptions.addAll([
        messaging.onRegistered.listen(_sendFid),
        FirebaseMessaging.onMessage.listen(
          (_) => _notifications.showNew(
            repository: RemoteNotificationRepository(ApiClient()),
          ),
        ),
        FirebaseMessaging.onMessageOpenedApp.listen(_open),
      ]);
      await messaging.register();
    } catch (_) {
    }
  }

  Future<void> openInitialMessage() async {
    try {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      if (message != null) await _open(message);
    } catch (_) {}
  }

  Future<void> stop() async {
    await _cancel();
    final fid = _fid;
    _fid = null;
    try {
      if (fid != null) {
        await ApiClient().deleteJson('/devices/${Uri.encodeComponent(fid)}');
      }
    } catch (_) {}
    try {
      await FirebaseMessaging.instance.unregister();
    } catch (_) {}
  }

  Future<void> _sendFid(String fid) async {
    _fid = fid;
    try {
      await ApiClient().postJson(
        '/devices',
        data: {'fid': fid, 'platform': 'android'},
      );
    } catch (_) {
    }
  }

  Future<void> _open(RemoteMessage message) => _notifications.openNotification({
    ...message.data,
    'id': message.data['notification_id'],
  });

  Future<void> _cancel() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }
}
