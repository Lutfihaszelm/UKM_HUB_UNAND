import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/ui/oprec/view_models/oprec_list_view_model.dart';

class MyRegistrationsViewModel extends AsyncNotifier<List<Registration>> {
  @override
  Future<List<Registration>> build() =>
      ref.watch(oprecRepositoryProvider).fetchMyRegistrations();

  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } catch (_) {}
  }
}

final myRegistrationsProvider =
    AsyncNotifierProvider.autoDispose<
      MyRegistrationsViewModel,
      List<Registration>
    >(MyRegistrationsViewModel.new, retry: oprecNoRetry);

class RegistrationDetailViewModel extends AsyncNotifier<Registration> {
  RegistrationDetailViewModel(this.id);

  final String id;

  @override
  Future<Registration> build() =>
      ref.watch(oprecRepositoryProvider).fetchRegistration(id);

  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } catch (_) {}
  }

  Future<void> cancel() async {
    final repository = ref.read(oprecRepositoryProvider);
    await repository.cancelRegistration(id);
    _afterChange(await repository.fetchRegistration(id));
  }

  Future<OprecPost> loadPostForEdit() async {
    final registration = await future;
    return ref
        .read(oprecRepositoryProvider)
        .fetchOprecPost(registration.postId);
  }

  Future<void> applyUpdate() async {
    final updated = await ref
        .read(oprecRepositoryProvider)
        .fetchRegistration(id);
    _afterChange(updated);
  }

  void _afterChange(Registration updated) {
    if (!ref.mounted) return;
    state = AsyncData(updated);
    ref.invalidate(myRegistrationsProvider);
  }
}

final registrationDetailProvider = AsyncNotifierProvider.autoDispose
    .family<RegistrationDetailViewModel, Registration, String>(
      RegistrationDetailViewModel.new,
      retry: oprecNoRetry,
    );
