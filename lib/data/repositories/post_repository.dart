import 'package:ukm_hub/data/model/post_dummy_data.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/domain/models/post.dart';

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
    return rawList
        .whereType<Map>()
        .map((m) => Post.fromJson(Map<String, dynamic>.from(m)))
        .toList(growable: false);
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
}
