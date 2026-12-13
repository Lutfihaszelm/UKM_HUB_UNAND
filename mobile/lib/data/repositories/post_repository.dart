import 'dart:async';

import 'package:ukm_hub/data/model/post_dummy_data.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/domain/models/post.dart';

/// Hasil toggle like postingan dari `/posts/:id/like`.
typedef PostLikeResult = ({bool liked, int likeCount});

/// Kontrak sumber data postingan Modul 1.
abstract class PostRepository {
  Future<List<Post>> fetchPosts({
    String scope = 'all',
    String? category,
    String? ukmId,
    String? query,
    int page = 1,
    int limit = 50,
  });

  Future<Post> fetchPostById(String id);

  Future<PostLikeResult> setPostLike(String postId, bool liked);
}

/// Implementasi remote ke PostgreSQL melalui Express `/api/v1/posts`.
class RemotePostRepository implements PostRepository {
  const RemotePostRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<Post>> fetchPosts({
    String scope = 'all',
    String? category,
    String? ukmId,
    String? query,
    int page = 1,
    int limit = 50,
  }) async {
    final trimmed = query?.trim();
    final body = await _client.getJson(
      '/posts',
      queryParameters: {
        'scope': scope,
        if (category != null && category.isNotEmpty) 'category': category,
        if (ukmId != null && ukmId.isNotEmpty) 'ukm_id': ukmId,
        if (trimmed != null && trimmed.isNotEmpty) 'q': trimmed,
        'page': page,
        'limit': limit,
      },
    );
    final rawList = body['data'];
    if (rawList is! List) return const <Post>[];
    final posts = rawList
        .whereType<Map>()
        .map((m) => Post.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    // Pastikan postingan terbaru selalu berada di posisi paling awal (kiri).
    posts.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    return posts;
  }

  @override
  Future<Post> fetchPostById(String id) async {
    final body = await _client.getJson('/posts/$id');
    final raw = body['data'];
    final map = raw is Map<String, dynamic>
        ? raw
        : (raw is Map ? Map<String, dynamic>.from(raw) : const <String, dynamic>{});
    return Post.fromJson(map);
  }

  @override
  Future<PostLikeResult> setPostLike(String postId, bool liked) async {
    final body = liked
        ? await _client.putJson('/posts/$postId/like')
        : await _client.deleteJson('/posts/$postId/like');
    final raw = body['data'];
    final map = raw is Map<String, dynamic>
        ? raw
        : (raw is Map ? Map<String, dynamic>.from(raw) : const <String, dynamic>{});
    return (
      liked: map['liked'] as bool? ?? liked,
      likeCount: (map['like_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class FakePostRepository implements PostRepository {
  const FakePostRepository({this.delay = const Duration(milliseconds: 160)});

  final Duration delay;

  @override
  Future<List<Post>> fetchPosts({
    String scope = 'all',
    String? category,
    String? ukmId,
    String? query,
    int page = 1,
    int limit = 50,
  }) async {
    await Future<void>.delayed(delay);
    final normalized = query?.trim().toLowerCase() ?? '';
    final result = kDummyPostList.where((post) {
      if (category != null && post.category != category) return false;
      if (ukmId != null && post.author.id != ukmId) return false;
      if (normalized.isEmpty) return true;

      return post.title.toLowerCase().contains(normalized) ||
          post.description.toLowerCase().contains(normalized) ||
          (post.content?.toLowerCase().contains(normalized) ?? false) ||
          post.author.name.toLowerCase().contains(normalized) ||
          post.tags.any((tag) => tag.toLowerCase().contains(normalized));
    }).toList();

    result.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    return result;
  }

  @override
  Future<Post> fetchPostById(String id) async {
    await Future<void>.delayed(delay);
    return kDummyPostList.firstWhere(
      (post) => post.id == id,
      orElse: () => throw StateError('Postingan $id tidak ditemukan.'),
    );
  }

  @override
  Future<PostLikeResult> setPostLike(String postId, bool liked) async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final post = await fetchPostById(postId);
    final nextCount = liked ? post.likeCount + 1 : (post.likeCount > 0 ? post.likeCount - 1 : 0);
    return (liked: liked, likeCount: nextCount);
  }
}

/// Stream controller siaran untuk daftar postingan dan detail postingan
/// sehingga `StreamBuilder` di Beranda dan Detail Postingan selalu sinkron.
class PostStreamHub {
  PostStreamHub._();

  static final PostStreamHub instance = PostStreamHub._();

  final _postsController = StreamController<List<Post>>.broadcast();
  final Map<String, StreamController<Post>> _postControllers = {};

  List<Post>? _latestPosts;
  final Map<String, Post> _latestPostById = {};

  List<Post>? get latestPosts => _latestPosts;
  Post? latestPost(String id) => _latestPostById[id];

  Stream<List<Post>> watchPosts(PostRepository repository) {
    refreshPosts(repository);
    return _postsController.stream;
  }

  Future<void> refreshPosts(PostRepository repository) async {
    try {
      final posts = await repository.fetchPosts();
      _latestPosts = posts;
      for (final p in posts) {
        _latestPostById[p.id] = p;
      }
      if (!_postsController.isClosed) {
        _postsController.add(posts);
      }
    } catch (e, st) {
      if (!_postsController.isClosed) {
        _postsController.addError(e, st);
      }
    }
  }

  Stream<Post> watchPostById(PostRepository repository, String id) {
    final controller = _postControllers.putIfAbsent(
      id,
      () => StreamController<Post>.broadcast(),
    );
    refreshPostById(repository, id);
    return controller.stream;
  }

  Future<void> refreshPostById(PostRepository repository, String id) async {
    final controller = _postControllers.putIfAbsent(
      id,
      () => StreamController<Post>.broadcast(),
    );
    try {
      final post = await repository.fetchPostById(id);
      _latestPostById[id] = post;
      _patchPostInList(post);
      if (!controller.isClosed) {
        controller.add(post);
      }
    } catch (e, st) {
      if (!controller.isClosed) {
        controller.addError(e, st);
      }
    }
  }

  void emitUpdatedPost(Post updated) {
    _latestPostById[updated.id] = updated;
    _patchPostInList(updated);
    final controller = _postControllers[updated.id];
    if (controller != null && !controller.isClosed) {
      controller.add(updated);
    }
  }

  void _patchPostInList(Post updated) {
    final list = _latestPosts;
    if (list == null) return;
    final idx = list.indexWhere((p) => p.id == updated.id);
    if (idx != -1) {
      final next = List<Post>.of(list);
      next[idx] = updated;
      _latestPosts = next;
      if (!_postsController.isClosed) {
        _postsController.add(next);
      }
    }
  }
}
