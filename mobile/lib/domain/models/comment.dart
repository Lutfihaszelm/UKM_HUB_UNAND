class Comment {
  const Comment({
    required this.id,
    required this.authorName,
    required this.content,
    required this.isMine,
    required this.likeCount,
    required this.likedByMe,
    this.createdAt,
    this.replyToName,
    this.replies = const [],
  });

  final String id;
  final String authorName;
  final String content;
  final bool isMine;
  final int likeCount;
  final bool likedByMe;
  final DateTime? createdAt;
  final String? replyToName;
  final List<Comment> replies;

  /// Inisial 1-3 huruf kapital dari nama penulis (mis. "Aldo dikala hujan" -> "ADH").
  String get initials {
    final parts = authorName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'U';
    return parts
        .take(3)
        .map((p) => p.replaceAll(RegExp(r'[^a-zA-Z0-9]'), ''))
        .where((p) => p.isNotEmpty)
        .map((p) => p[0].toUpperCase())
        .join();
  }

  factory Comment.fromJson(Map<String, dynamic> json) => Comment(
    id: json['id'] as String,
    authorName: (json['author'] as Map)['display_name'] as String,
    content: json['content'] as String,
    isMine: json['is_mine'] as bool? ?? false,
    likeCount: json['like_count'] as int? ?? 0,
    likedByMe: json['liked_by_me'] as bool? ?? false,
    createdAt: DateTime.tryParse((json['created_at'] ?? '').toString())
        ?.toLocal(),
    replyToName: (json['reply_to'] as Map?)?['display_name'] as String?,
    replies: (json['replies'] as List? ?? const [])
        .map((e) => Comment.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}
