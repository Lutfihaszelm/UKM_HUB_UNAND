import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/modul1_providers.dart';
import 'package:ukm_hub/data/repositories/notification_repository.dart';
import 'package:ukm_hub/domain/models/notification_item.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/view_models/feed_provider.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/view_models/follow_provider.dart';

/// Notifikasi in-app (FR-13).
///
/// Ketika memakai [RemoteNotificationRepository], server PostgreSQL telah
/// memfilter notifikasi milik pengguna aktif (`GET /api/v1/notifications`).
/// Ketika memakai [FakeNotificationRepository] di pengujian lokal, penyaringan
/// dilakukan di klien memakai UKM yang diikuti + `post_id`.
final notificationListProvider =
    AsyncNotifierProvider<NotificationNotifier, List<NotificationItem>>(
      NotificationNotifier.new,
    );

class NotificationNotifier extends AsyncNotifier<List<NotificationItem>> {
  @override
  Future<List<NotificationItem>> build() async {
    final repository = ref.watch(notificationRepositoryProvider);
    final page = await repository.fetchNotifications(limit: 50);

    if (repository is RemoteNotificationRepository) {
      final items = List<NotificationItem>.from(page.items)
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    }

    final followed = await ref.watch(followedUkmIdsProvider.future);
    final posts = await ref.watch(allPostsProvider.future);
    final ukmByPostId = {for (final post in posts) post.id: post.author.id};

    final items = page.items.where((item) {
      if (item.type != NotificationType.newPost) return false;
      final ukmId = ukmByPostId[item.postId];
      return ukmId != null && followed.contains(ukmId);
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return items;
  }

  Future<void> markRead(String id) async {
    final current = state.value ?? const <NotificationItem>[];
    final updated = current
        .map((item) => item.id == id ? item.copyWith(isRead: true) : item)
        .toList(growable: false);
    state = AsyncData(updated);

    try {
      await ref.read(notificationRepositoryProvider).markRead(id);
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }

  Future<void> markAllRead() async {
    final current = state.value ?? const <NotificationItem>[];
    final updated = current
        .map((item) => item.copyWith(isRead: true))
        .toList(growable: false);
    state = AsyncData(updated);

    try {
      await ref.read(notificationRepositoryProvider).markAllRead();
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }
}

final unreadNotificationCountProvider = Provider<int>((ref) {
  final items = ref.watch(notificationListProvider).value ?? const [];
  return items.where((item) => !item.isRead).length;
});
