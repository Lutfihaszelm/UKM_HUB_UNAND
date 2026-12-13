import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:ukm_hub/config/api_config.dart';
import 'package:ukm_hub/data/repositories/notification_repository.dart';
import 'package:ukm_hub/data/repositories/post_repository.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/domain/models/notification_item.dart';
import 'package:ukm_hub/routing/app_routes.dart';

/// Layanan polling notifikasi periodik (30 detik) pengganti FCM/Firebase.
///
/// Mengikuti aturan wajib `Aturan Project Mobile 2026` & `docs/api-contract.md`:
/// - Tanpa Firebase / FCM.
/// - Memakai Android Foreground Service (`dataSync`) + `Timer.periodic` 30 detik.
/// - Polling pertama sesudah login hanya menyimpan `meta.server_time` dari
///   `GET /notifications?limit=50` dan menandai id-nya sebagai sudah tampil, agar
///   notifikasi lama (termasuk yang masuk jendela tumpang tindih 1 menit) tidak
///   memicu popup.
/// - Polling berikutnya mengirim `?since=<server_time - 1 menit>` dan menampilkan
///   notifikasi baru lewat `flutter_local_notifications`. Notifikasi yang sudah
///   pernah tampil (id disimpan di shared_preferences) tidak ditampilkan lagi.
class NotificationPollingService {
  NotificationPollingService._();

  static final NotificationPollingService instance =
      NotificationPollingService._();

  static const int _kForegroundServiceNotificationId = 9001;
  static const String _kServiceChannelId = 'ukm_hub_sync_service';
  static const String _kAlertChannelId = 'ukm_hub_alerts';

  /// Batas id yang diingat. Jendela tumpang tindih polling hanya 1 menit,
  /// jadi cukup mengingat id terbaru saja.
  static const int _kMaxRememberedIds = 200;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final Set<String> _shownIds = <String>{};

  Timer? _timer;
  bool _initialized = false;
  bool _isPolling = false;

  GlobalKey<NavigatorState>? navigatorKey;
  VoidCallback? onNotificationsUpdated;

  bool get isRunning => _timer?.isActive ?? false;

  bool get _isAndroidPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Inisialisasi plugin notifikasi lokal & minta izin Android 13+.
  Future<void> ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;

    if (!_isAndroidPlatform) return;

    try {
      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.requestNotificationsPermission();
    } catch (_) {
      // Diabaikan pada lingkungan headless / emulator tanpa layanan penuh.
    }
  }

  /// Memulai foreground service Android dan timer polling 30 detik.
  Future<void> start({
    NotificationRepository? repository,
    Duration interval = ApiConfig.notificationPollInterval,
  }) async {
    final token = StorageService.instance.authToken?.trim();
    if (token == null || token.isEmpty) return;

    await ensureInitialized();
    await _startAndroidForegroundService();

    _timer?.cancel();
    final activeRepo = repository ?? RemoteNotificationRepository(ApiClient());

    // Jalankan satu kali segera untuk inisialisasi anchor `server_time`
    // atau mengambil notifikasi terbaru.
    await pollOnce(repository: activeRepo);

    _timer = Timer.periodic(interval, (_) {
      unawaited(pollOnce(repository: activeRepo));
    });
  }

  /// Menghentikan timer polling dan foreground service Android (saat logout).
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _shownIds.clear();

    if (!_isAndroidPlatform) return;
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.stopForegroundService();
    } catch (_) {
      // Aman diabaikan bila service belum berjalan.
    }
  }

  /// Mengeksekusi satu siklus polling ke `GET /api/v1/notifications`.
  ///
  /// Dapat dipanggil langsung pada unit test dengan menyuntikkan [repository]
  /// dan callback [localPresenter].
  Future<int> pollOnce({
    required NotificationRepository repository,
    Future<void> Function(NotificationItem item)? localPresenter,
  }) async {
    if (_isPolling) return 0;
    _isPolling = true;

    try {
      // Pulihkan id yang sudah tampil sebelum aplikasi terakhir ditutup.
      if (_shownIds.isEmpty) {
        _shownIds.addAll(StorageService.instance.shownNotificationIds);
      }

      final savedSince = StorageService.instance.lastNotificationServerTime;

      // Polling pertama setelah login: rekam anchor `server_time` saja.
      if (savedSince == null || savedSince.isEmpty) {
        final initialPage = await repository.fetchNotifications(limit: 50);
        await StorageService.instance.setLastNotificationServerTime(
          initialPage.serverTime.toUtc().toIso8601String(),
        );
        for (final item in initialPage.items) {
          _shownIds.add(item.id);
        }
        await _persistShownIds();
        return 0;
      }

      // `since` dimundurkan (lihat ApiConfig.notificationSinceOverlap) agar
      // notifikasi yang commit terlambat tidak terlewat; duplikatnya disaring
      // lewat _shownIds di bawah.
      final sinceUtc = DateTime.tryParse(savedSince)?.toUtc();
      final page = await repository.fetchNotifications(
        since: sinceUtc?.subtract(ApiConfig.notificationSinceOverlap),
        limit: 50,
      );

      await StorageService.instance.setLastNotificationServerTime(
        page.serverTime.toUtc().toIso8601String(),
      );

      var displayedCount = 0;
      // Urutkan dari yang paling awal ke paling baru saat menampilkan popup.
      final chronological = List<NotificationItem>.from(page.items)
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

      for (final item in chronological) {
        if (item.isRead || _shownIds.contains(item.id)) continue;
        _shownIds.add(item.id);
        if (localPresenter != null) {
          await localPresenter(item);
        } else {
          await _showAndroidNotification(item);
        }
        displayedCount++;
      }
      if (displayedCount > 0) {
        await _persistShownIds();
      }

      if (page.items.isNotEmpty) {
        onNotificationsUpdated?.call();
      }

      return displayedCount;
    } catch (_) {
      // Kegagalan jaringan sementara tidak menghentikan timer berikutnya.
      return 0;
    } finally {
      _isPolling = false;
    }
  }

  /// Simpan id terbaru ke shared_preferences (Set Dart menjaga urutan sisip,
  /// jadi yang dibuang adalah id paling lama).
  Future<void> _persistShownIds() async {
    if (_shownIds.length > _kMaxRememberedIds) {
      final keep = _shownIds.skip(_shownIds.length - _kMaxRememberedIds).toList();
      _shownIds
        ..clear()
        ..addAll(keep);
    }
    await StorageService.instance.setShownNotificationIds(_shownIds.toList());
  }

  Future<void> _startAndroidForegroundService() async {
    if (!_isAndroidPlatform) return;
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.startForegroundService(
        id: _kForegroundServiceNotificationId,
        title: 'UKM Hub Unand',
        body: 'Sinkronisasi notifikasi UKM aktif',
        notificationDetails: const AndroidNotificationDetails(
          _kServiceChannelId,
          'Sinkronisasi UKM Hub',
          channelDescription:
              'Menjaga pembaruan notifikasi UKM tetap berjalan tanpa FCM.',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          showWhen: false,
        ),
        foregroundServiceTypes: {
          AndroidServiceForegroundType.foregroundServiceTypeDataSync,
        },
      );
    } catch (_) {
      // Bila perangkat menolak foreground service, Timer.periodic tetap jalan saat app aktif.
    }
  }

  Future<void> _showAndroidNotification(NotificationItem item) async {
    if (!_isAndroidPlatform) return;
    try {
      final notificationId = item.id.hashCode & 0x7fffffff;
      final payload = jsonEncode({
        'id': item.id,
        'type': item.type.value,
        'post_id': item.postId,
        'ref_id': item.refId,
      });

      await _plugin.show(
        id: notificationId == 0 ? 1 : notificationId,
        title: item.title,
        body: item.body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _kAlertChannelId,
            'Kabar Terbaru UKM',
            channelDescription:
                'Notifikasi postingan baru, balasan komentar, dan status oprec.',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: payload,
      );
    } catch (_) {
      // Diabaikan jika izin notifikasi ditolak pengguna.
    }
  }

  Future<void> _onNotificationTapped(NotificationResponse response) async {
    var data = <String, dynamic>{};
    try {
      data = Map<String, dynamic>.from(
        jsonDecode(response.payload ?? '{}') as Map,
      );
    } catch (_) {}
    await openNotification(data);
  }

  /// Buka layar tujuan notifikasi (dipakai juga oleh PushService).
  Future<void> openNotification(Map<String, dynamic> decoded) async {
    final nav = navigatorKey?.currentState;
    if (nav == null) return;

    try {
      final notifId = decoded['id']?.toString();
      final postId =
          (decoded['post_id'] ?? decoded['ref_id'])?.toString().trim();

      final client = ApiClient();
      if (notifId != null && notifId.isNotEmpty) {
        unawaited(
          RemoteNotificationRepository(client)
              .markRead(notifId)
              .then((_) => onNotificationsUpdated?.call())
              .catchError((_) {}),
        );
      }

      final refId = decoded['ref_id']?.toString().trim() ?? '';
      if (decoded['type'] == 'registration_status' && refId.isNotEmpty) {
        nav.pushNamed(AppRoutes.registrationDetail, arguments: refId);
        return;
      }

      if (postId != null && postId.isNotEmpty) {
        final post = await RemotePostRepository(client).fetchPostById(postId);
        nav.pushNamed(AppRoutes.ukmPostDetail, arguments: post);
        return;
      }
    } catch (_) {
      // Fallback ke daftar notifikasi bila gagal memuat detail postingan.
    }

    nav.pushNamed(AppRoutes.notifications);
  }
}
