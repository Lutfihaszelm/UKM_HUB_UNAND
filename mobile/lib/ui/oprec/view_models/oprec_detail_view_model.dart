import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/ui/oprec/view_models/oprec_list_view_model.dart';
import 'package:ukm_hub/ui/oprec/view_models/registration_view_models.dart';

class OprecDetailViewModel extends AsyncNotifier<Registration?> {
  OprecDetailViewModel(this.postId);

  final String postId;

  @override
  Future<Registration?> build() async {
    try {
      final mine = await ref.watch(myRegistrationsProvider.future);
      for (final registration in mine) {
        if (registration.postId == postId &&
            registration.status != RegistrationStatus.dibatalkan) {
          return registration;
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  void registered(Registration registration) =>
      state = AsyncData(registration);

  Future<void> refresh() async {
    ref.invalidate(myRegistrationsProvider);
    try {
      await future;
    } catch (_) {}
  }
}

final oprecDetailProvider = AsyncNotifierProvider.autoDispose
    .family<OprecDetailViewModel, Registration?, String>(
      OprecDetailViewModel.new,
      retry: oprecNoRetry,
    );
