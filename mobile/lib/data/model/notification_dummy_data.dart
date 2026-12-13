import 'package:ukm_hub/domain/models/notification_item.dart';
import 'package:ukm_hub/data/model/post_dummy_data.dart';

final List<NotificationItem> kDummyNotificationList =
    List<NotificationItem>.unmodifiable(
      kDummyPostList.map(
        (post) => NotificationItem(
          id: 'notif-${post.id}',
          type: NotificationType.newPost,
          title: '${post.author.name} memposting kabar baru',
          body: post.title,
          refId: post.id,
          postId: post.id,
          isRead: post.id == 'post-02',
          createdAt: post.publishedAt,
        ),
      ),
    );
