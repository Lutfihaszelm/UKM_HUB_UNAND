import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/domain/models/post.dart';
import 'package:ukm_hub/domain/models/ukm.dart';
import 'package:ukm_hub/config/modul1_providers.dart';

final searchQueryProvider = NotifierProvider<SearchQueryNotifier, String>(
  SearchQueryNotifier.new,
);

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void update(String query) => state = query;

  void clear() => state = '';
}

final ukmListProvider = FutureProvider<List<Ukm>>((ref) {
  final repository = ref.watch(ukmRepositoryProvider);
  return repository.fetchUkms();
});

final ukmCategoryFilterProvider =
    NotifierProvider<UkmCategoryFilterNotifier, String?>(
      UkmCategoryFilterNotifier.new,
    );

class UkmCategoryFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setCategory(String category) => state = category;

  void clear() => state = null;
}

final ukmCategoriesProvider = Provider<List<String>>((ref) {
  final items = ref.watch(ukmListProvider).value ?? const <Ukm>[];
  final categories =
      items.map((ukm) => ukm.category).whereType<String>().toSet().toList()
        ..sort();
  return categories;
});

final filteredUkmListProvider = Provider<AsyncValue<List<Ukm>>>((ref) {
  final query = ref.watch(searchQueryProvider).trim().toLowerCase();
  final category = ref.watch(ukmCategoryFilterProvider);
  final list = ref.watch(ukmListProvider);

  return list.whenData((items) {
    return items
        .where((ukm) {
          if (category != null && ukm.category != category) return false;
          if (query.isEmpty) return true;
          return ukm.name.toLowerCase().contains(query) ||
              ukm.description.toLowerCase().contains(query) ||
              (ukm.category?.toLowerCase().contains(query) ?? false);
        })
        .toList(growable: false);
  });
});

final ukmDetailProvider = FutureProvider.family<Ukm, String>((ref, id) {
  final repository = ref.watch(ukmRepositoryProvider);
  return repository.fetchUkmById(id);
});

final ukmPostsProvider = FutureProvider.family<List<Post>, String>((ref, id) {
  final repository = ref.watch(postRepositoryProvider);
  return repository.fetchPosts(ukmId: id);
});

final filteredUkmCountProvider = Provider<int>((ref) {
  return ref.watch(filteredUkmListProvider).value?.length ?? 0;
});
