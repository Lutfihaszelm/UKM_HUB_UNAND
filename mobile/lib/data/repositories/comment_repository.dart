import 'dart:async';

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

  Future<void> report(String id, {String reason = 'lainnya'}) =>
      _client.postJson('/comments/$id/report', data: {'reason': reason});
}

final commentRepositoryProvider = Provider(
  (ref) => CommentRepository(ApiClient()),
);

final commentsProvider = FutureProvider.autoDispose
    .family<List<Comment>, String>(
      (ref, postId) => ref.watch(commentRepositoryProvider).fetch(postId),
    );

/// Stream controller siaran per postingan agar `CommentSection` memakai `StreamBuilder`.
class CommentStreamHub {
  CommentStreamHub._();

  static final CommentStreamHub instance = CommentStreamHub._();

  final Map<String, StreamController<List<Comment>>> _controllers = {};
  final Map<String, List<Comment>> _latest = {};

  List<Comment>? latest(String postId) => _latest[postId];

  Stream<List<Comment>> watch(CommentRepository repository, String postId) {
    final controller = _controllers.putIfAbsent(
      postId,
      () => StreamController<List<Comment>>.broadcast(),
    );
    refresh(repository, postId);
    return controller.stream;
  }

  Future<void> refresh(CommentRepository repository, String postId) async {
    final controller = _controllers.putIfAbsent(
      postId,
      () => StreamController<List<Comment>>.broadcast(),
    );
    try {
      final comments = await repository.fetch(postId);
      _latest[postId] = comments;
      if (!controller.isClosed) {
        controller.add(comments);
      }
    } catch (e, st) {
      if (!controller.isClosed) {
        controller.addError(e, st);
      }
    }
  }
}
