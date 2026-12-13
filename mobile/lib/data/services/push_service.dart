import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import 'package:ukm_hub/data/repositories/notification_repository.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/data/services/notification_polling_service.dart';

/// Notifikasi push lewat FCM. Tampilan lokal dan navigasi memakai
/// [NotificationPollingService] agar tidak dobel selama polling masih ada.
class PushService {
  PushService._();

  static final PushService instance = PushService._();

  final _polling = NotificationPollingService.instance;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  String? _fid;

  Future<void> start() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      await _cancel();
      // Dengarkan dulu, baru register(), supaya FID tidak terlewat.
      _subscriptions.addAll([
        messaging.onRegistered.listen(_sendFid),
        FirebaseMessaging.onMessage.listen(
          (_) => _polling.pollOnce(
            repository: RemoteNotificationRepository(ApiClient()),
          ),
        ),
        FirebaseMessaging.onMessageOpenedApp.listen(_open),
      ]);
      await messaging.register();
    } catch (_) {
      // Tanpa Google Play services atau jaringan: polling tetap jalan.
    }
  }

  /// Aplikasi dibuka dari keadaan tertutup lewat ketukan notifikasi.
  Future<void> openInitialMessage() async {
    try {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      if (message != null) await _open(message);
    } catch (_) {}
  }

  /// Dipanggil sebelum token login dihapus.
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
      // Bila DELETE gagal, server menghapus FID setelah FCM menolaknya.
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
      // Dicoba lagi saat aplikasi dibuka berikutnya.
    }
  }

  Future<void> _open(RemoteMessage message) => _polling.openNotification({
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
