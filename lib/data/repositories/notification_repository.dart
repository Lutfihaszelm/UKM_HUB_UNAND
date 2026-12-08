import 'package:ukm_hub/data/model/notification_dummy_data.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/domain/models/notification_item.dart';

/// Kontrak notifikasi. Endpoint asli: `GET /notifications`,
/// `PATCH /notifications/{id}/read`, dan `POST /notifications/read-all`.
abstract class NotificationRepository {
  Future<NotificationPage> fetchNotifications({
    DateTime? since,
    bool unreadOnly = false,
    int page = 1,
    int limit = 50,
  });

  Future<void> markRead(String id);

  Future<void> markAllRead();
}

/// Implementasi remote ke PostgreSQL melalui `/api/v1/notifications`.
class RemoteNotificationRepository implements NotificationRepository {
  const RemoteNotificationRepository(this._client);

  final ApiClient _client;

  @override
  Future<NotificationPage> fetchNotifications({
    DateTime? since,
    bool unreadOnly = false,
    int page = 1,
    int limit = 50,
  }) async {
    final body = await _client.getJson(
      '/notifications',
      queryParameters: {
        if (since != null) 'since': since.toUtc().toIso8601String(),
        if (unreadOnly) 'unread_only': 'true',
        'page': page,
        'limit': limit,
      },
    );

    final rawList = body['data'];
    final items = rawList is List
        ? rawList
              .whereType<Map>()
              .map((m) => NotificationItem.fromJson(Map<String, dynamic>.from(m)))
              .toList(growable: false)
        : const <NotificationItem>[];

    final rawMeta = body['meta'];
    final meta = rawMeta is Map ? Map<String, dynamic>.from(rawMeta) : const <String, dynamic>{};
    final unreadCount = (meta['unread_count'] as num?)?.toInt() ??
        items.where((item) => !item.isRead).length;
    final serverTime =
        DateTime.tryParse((meta['server_time'] ?? '').toString())?.toUtc() ??
            DateTime.now().toUtc();

    return NotificationPage(
      items: items,
      unreadCount: unreadCount,
      serverTime: serverTime,
    );
  }

  @override
  Future<void> markRead(String id) async {
    await _client.patchJson('/notifications/$id/read');
  }

  @override
  Future<void> markAllRead() async {
    await _client.postJson('/notifications/read-all');
  }
}

/// Implementasi dummy yang mengingat notifikasi yang sudah dibaca pada pengujian lokal.
class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository({this.delay = const Duration(milliseconds: 120)})
    : _readIds = {
        for (final item in kDummyNotificationList)
          if (item.isRead) item.id,
      };

  final Duration delay;
  final Set<String> _readIds;

  @override
  Future<NotificationPage> fetchNotifications({
    DateTime? since,
    bool unreadOnly = false,
    int page = 1,
    int limit = 50,
  }) async {
    await Future<void>.delayed(delay);

    final items =
        kDummyNotificationList
            .map((item) => item.copyWith(isRead: _readIds.contains(item.id)))
            .where((item) => since == null || item.createdAt.isAfter(since))
            .where((item) => !unreadOnly || !item.isRead)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return NotificationPage(
      items: items,
      unreadCount: items.where((item) => !item.isRead).length,
      serverTime: DateTime.now().toUtc(),
    );
  }

  @override
  Future<void> markRead(String id) async {
    await Future<void>.delayed(delay);
    _readIds.add(id);
  }

  @override
  Future<void> markAllRead() async {
    await Future<void>.delayed(delay);
    _readIds.addAll(kDummyNotificationList.map((item) => item.id));
  }
}
