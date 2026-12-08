// lib/data/services/storage_service.dart
// ===========================================================================
// StorageService — Persistensi Data Lokal (shared_preferences + JSON)
// Menyimpan: sesi & token JWT, profil, komentar lokal, like, dan state polling
// ===========================================================================

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  // ─── Key constants ───────────────────────────────────────────────────────
  static const _kLoggedIn = 'auth_is_logged_in';
  static const _kAuthToken = 'auth_jwt_token';
  static const _kUserJson = 'auth_user_json';
  static const _kUsername = 'auth_username';
  static const _kEmail = 'auth_email';
  static const _kAvatarInitial = 'auth_avatar_initial';
  static const _kNotifLastSince = 'notif_last_server_time';
  static const _kNotifShownIds = 'notif_shown_ids';

  // ─── Profile persistence keys ─────────────────────────────────────────────
  static const _kProfileImage = 'profile_image_path';
  static const _kProfileBio = 'profile_bio';
  static const _kProfileBirthDate = 'profile_birth_date';
  static const _kProfileBirthPlace = 'profile_birth_place';
  static const _kProfileAddress = 'profile_address';

  static const _kPostLiked = 'post_liked_'; // + postId
  static const _kPostLikeCount = 'post_like_count_'; // + postId

  static const _kComments = 'comments_'; // + postId  → JSON list
  static const _kCommentLikes = 'comment_likes_'; // + postId → JSON map {id: count}
  static const _kCommentLikedByMe = 'comment_liked_me_'; // + postId → JSON set [ids]

  static const _kReports = 'reports_'; // + postId → JSON list

  // ─── Instance (nullable agar widget test tanpa init() tidak LateError) ───
  SharedPreferences? _prefs;

  // ─── Theme keys ───────────────────────────────────────────────────────────
  static const _kIsDarkMode = 'ui_is_dark_mode';

  /// Dipanggil satu kali di main() sebelum runApp.
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  /// Get the saved dark‑mode preference (default false).
  bool get isDarkMode => _prefs?.getBool(_kIsDarkMode) ?? false;

  /// Persist the dark‑mode choice.
  Future<void> setDarkMode(bool value) async {
    final prefs = await _ensurePrefs();
    await prefs.setBool(_kIsDarkMode, value);
  }

  // ===========================================================================
  // AUTH & JWT SESSION
  // ===========================================================================

  Future<void> saveLoginSession({
    required String username,
    required String email,
    required String avatarInitial,
    String? token,
    Map<String, dynamic>? userJson,
  }) async {
    final prefs = await _ensurePrefs();
    await prefs.setBool(_kLoggedIn, true);
    await prefs.setString(_kUsername, username);
    await prefs.setString(_kEmail, email);
    await prefs.setString(_kAvatarInitial, avatarInitial);
    if (token != null) {
      await prefs.setString(_kAuthToken, token);
    }
    if (userJson != null) {
      await prefs.setString(_kUserJson, jsonEncode(userJson));
    }
  }

  Future<void> clearLoginSession() async {
    final prefs = await _ensurePrefs();
    await prefs.remove(_kLoggedIn);
    await prefs.remove(_kAuthToken);
    await prefs.remove(_kUserJson);
    await prefs.remove(_kUsername);
    await prefs.remove(_kEmail);
    await prefs.remove(_kAvatarInitial);
    await prefs.remove(_kNotifLastSince);
    await prefs.remove(_kNotifShownIds);
  }

  bool get isLoggedIn => _prefs?.getBool(_kLoggedIn) ?? false;
  String? get authToken => _prefs?.getString(_kAuthToken);
  String get username => _prefs?.getString(_kUsername) ?? 'Pengguna';
  String get email => _prefs?.getString(_kEmail) ?? '';
  String get avatarInitial => _prefs?.getString(_kAvatarInitial) ?? 'U';

  Map<String, dynamic>? get userJson {
    final raw = _prefs?.getString(_kUserJson);
    if (raw == null || raw.isEmpty) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  String? get lastNotificationServerTime => _prefs?.getString(_kNotifLastSince);

  Future<void> setLastNotificationServerTime(String isoUtc) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_kNotifLastSince, isoUtc);
  }

  /// Id notifikasi yang sudah pernah ditampilkan sebagai popup, agar tidak
  /// muncul dua kali walau aplikasi ditutup lalu dibuka lagi.
  List<String> get shownNotificationIds =>
      _prefs?.getStringList(_kNotifShownIds) ?? const <String>[];

  Future<void> setShownNotificationIds(List<String> ids) async {
    final prefs = await _ensurePrefs();
    await prefs.setStringList(_kNotifShownIds, ids);
  }

  /// Mengambil nama pengguna dari data login, email, atau username.
  String get displayName {
    final uname = username.trim();
    if (uname.isNotEmpty && uname != 'Pengguna') {
      return uname;
    }
    final em = email.trim();
    if (em.isNotEmpty && em.contains('@')) {
      return em.split('@').first;
    } else if (em.isNotEmpty) {
      return em;
    }
    return 'farrel';
  }

  // ─── Profile Getters & Setters ───────────────────────────────────────────
  String get profileImagePath =>
      _prefs?.getString(_kProfileImage) ?? 'assets/images/lutfi_profile.jpg';
  Future<void> setProfileImagePath(String path) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_kProfileImage, path);
  }

  String get profileBio => _prefs?.getString(_kProfileBio) ?? '';
  Future<void> setProfileBio(String bio) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_kProfileBio, bio);
  }

  String get profileBirthDate =>
      _prefs?.getString(_kProfileBirthDate) ?? '31 Januari 2006';
  Future<void> setProfileBirthDate(String val) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_kProfileBirthDate, val);
  }

  String get profileBirthPlace =>
      _prefs?.getString(_kProfileBirthPlace) ?? 'Padang';
  Future<void> setProfileBirthPlace(String val) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_kProfileBirthPlace, val);
  }

  String get profileAddress =>
      _prefs?.getString(_kProfileAddress) ?? 'Padang, Sumatera Barat';
  Future<void> setProfileAddress(String val) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_kProfileAddress, val);
  }

  // ===========================================================================
  // LIKE POSTINGAN
  // ===========================================================================

  bool isPostLiked(String postId) =>
      _prefs?.getBool('$_kPostLiked$postId') ?? false;

  int getPostLikeCount(String postId, {int defaultCount = 0}) =>
      _prefs?.getInt('$_kPostLikeCount$postId') ?? defaultCount;

  Future<void> togglePostLike(String postId, {required int currentCount}) async {
    final prefs = await _ensurePrefs();
    final liked = isPostLiked(postId);
    await prefs.setBool('$_kPostLiked$postId', !liked);
    await prefs.setInt(
      '$_kPostLikeCount$postId',
      liked ? currentCount - 1 : currentCount + 1,
    );
  }

  // ===========================================================================
  // KOMENTAR
  // ===========================================================================

  Future<void> saveComments(
    String postId,
    List<Map<String, dynamic>> comments,
  ) async {
    final prefs = await _ensurePrefs();
    final safeList = comments.map((c) {
      final copy = Map<String, dynamic>.from(c);
      if (copy['timestamp'] is DateTime) {
        copy['timestamp'] =
            (copy['timestamp'] as DateTime).millisecondsSinceEpoch;
      }
      return copy;
    }).toList();
    await prefs.setString('$_kComments$postId', jsonEncode(safeList));
  }

  List<Map<String, dynamic>>? loadComments(String postId) {
    final raw = _prefs?.getString('$_kComments$postId');
    if (raw == null) return null;
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  int getCommentCount(String postId, {int defaultCount = 0}) {
    final raw = _prefs?.getString('$_kComments$postId');
    if (raw == null) return defaultCount;
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.length;
  }

  // ===========================================================================
  // LIKE KOMENTAR
  // ===========================================================================

  Future<void> saveCommentLikes(
    String postId, {
    required Map<String, int> likeMap,
    required Set<String> likedByMeIds,
  }) async {
    final prefs = await _ensurePrefs();
    await prefs.setString('$_kCommentLikes$postId', jsonEncode(likeMap));
    await prefs.setString(
      '$_kCommentLikedByMe$postId',
      jsonEncode(likedByMeIds.toList()),
    );
  }

  Map<String, int> loadCommentLikeCounts(String postId) {
    final raw = _prefs?.getString('$_kCommentLikes$postId');
    if (raw == null) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((k, v) => MapEntry(k, v as int));
  }

  Set<String> loadCommentLikedByMe(String postId) {
    final raw = _prefs?.getString('$_kCommentLikedByMe$postId');
    if (raw == null) return {};
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.cast<String>().toSet();
  }

  // ===========================================================================
  // LAPORAN KOMENTAR
  // ===========================================================================

  Future<void> addReport(
    String postId, {
    required String commentId,
    required String reason,
    required String reportedBy,
  }) async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString('$_kReports$postId');
    final List<dynamic> list = raw != null ? jsonDecode(raw) as List : [];
    list.add({
      'commentId': commentId,
      'reason': reason,
      'reportedBy': reportedBy,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    await prefs.setString('$_kReports$postId', jsonEncode(list));
  }

  List<Map<String, dynamic>> loadReports(String postId) {
    final raw = _prefs?.getString('$_kReports$postId');
    if (raw == null) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  // ===========================================================================
  // UTILITY
  // ===========================================================================

  Future<void> clearAll() async {
    final prefs = await _ensurePrefs();
    await prefs.clear();
  }
}
