import 'package:shared_preferences/shared_preferences.dart';

import 'package:ukm_hub/data/model/ukm_dummy_data.dart';

class FollowStore {
  const FollowStore();

  static const String key = 'followed_ukm_ids';

  Future<Set<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(key);

      if (stored == null) return {...kInitialFollowedUkmIds};
      return stored.toSet();
    } catch (_) {
      return {...kInitialFollowedUkmIds};
    }
  }

  Future<void> save(Set<String> ids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(key, ids.toList()..sort());
    } catch (_) {
    }
  }
}
