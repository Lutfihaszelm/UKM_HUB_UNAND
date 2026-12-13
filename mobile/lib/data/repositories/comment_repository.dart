import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/domain/models/comment.dart';

/// Endpoint 12 sampai 17 di `docs/api-contract.md`.
class CommentRepository {
  const CommentRepository(this._client);

  final ApiClient _client;

  Future<List<Comment>> fetch(String postId) async {
    final body = await _client.getJson(
      '/posts/$postId/comments',
      queryParameters: {'limit': 50},
    );
    return (body['data'] as List)
        .map((e) => Comment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> add(String postId, String content, {String? replyToId}) =>
      _client.postJson(
        '/posts/$postId/comments',
        data: {'content': content, 'reply_to_id': replyToId},
      );

  Future<void> edit(String id, String content) =>
      _client.patchJson('/comments/$id', data: {'content': content});

  Future<void> delete(String id) => _client.deleteJson('/comments/$id');

  Future<void> setLike(String id, bool liked) => liked
      ? _client.putJson('/comments/$id/like')
      : _client.deleteJson('/comments/$id/like');
}

final commentRepositoryProvider = Provider(
  (ref) => CommentRepository(ApiClient()),
);

final commentsProvider = FutureProvider.autoDispose
    .family<List<Comment>, String>(
      (ref, postId) => ref.watch(commentRepositoryProvider).fetch(postId),
    );
