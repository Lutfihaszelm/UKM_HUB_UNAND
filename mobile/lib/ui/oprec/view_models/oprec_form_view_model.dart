import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import 'package:ukm_hub/config/api_config.dart';
import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/data/repositories/oprec_repository.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/ui/oprec/view_models/registration_view_models.dart';
import 'package:ukm_hub/utils/validators.dart';

const int kMaxRegistrationFileBytes = 2 * 1024 * 1024;

typedef OprecFormArgs = ({OprecPost post, Registration? initial});

typedef OprecFormFields = ({
  String name,
  String nim,
  String prodi,
  String whatsapp,
  String motivation,
});

class PickedSlotFile {
  final XFile file;
  final int size;
  final Uint8List? preview;
  final String? error;

  const PickedSlotFile({
    required this.file,
    required this.size,
    this.preview,
    this.error,
  });
}

class OprecFormState {
  final Map<String, PickedSlotFile> picked;
  final bool isSubmitting;

  const OprecFormState({this.picked = const {}, this.isSubmitting = false});

  OprecFormState copyWith({
    Map<String, PickedSlotFile>? picked,
    bool? isSubmitting,
  }) => OprecFormState(
    picked: picked ?? this.picked,
    isSubmitting: isSubmitting ?? this.isSubmitting,
  );
}

sealed class OprecSubmitResult {
  const OprecSubmitResult();
}

final class OprecSubmitted extends OprecSubmitResult {
  final Registration registration;
  const OprecSubmitted(this.registration);
}

final class OprecSubmitRejected extends OprecSubmitResult {
  final String message;
  final bool isError;
  const OprecSubmitRejected(this.message, {this.isError = true});
}

class OprecFormViewModel extends Notifier<OprecFormState> {
  OprecFormViewModel(this.args);

  final OprecFormArgs args;

  OprecPost get post => args.post;
  Registration? get initial => args.initial;
  bool get isEdit => initial != null;
  List<RequiredFile> get slots => post.requiredFiles;

  @override
  OprecFormState build() => const OprecFormState();

  String? existingFileName(String slotId) {
    for (final file in initial?.files ?? const <RegistrationFile>[]) {
      if (file.requiredFileId == slotId) return file.name;
    }
    return null;
  }

  String? slotError(RequiredFile slot) {
    final picked = state.picked[slot.id];
    if (picked == null) {
      if (existingFileName(slot.id) != null) return null;
      return slot.isRequired ? 'Berkas wajib diunggah' : null;
    }
    return picked.error;
  }

  bool canSubmit(OprecFormFields fields) =>
      !state.isSubmitting &&
      Validators.name(fields.name) == null &&
      Validators.nim(fields.nim) == null &&
      Validators.prodi(fields.prodi) == null &&
      Validators.whatsapp(fields.whatsapp) == null &&
      Validators.motivation(fields.motivation) == null &&
      slots.every((slot) => slotError(slot) == null);

  Future<void> attachFile(RequiredFile slot, XFile file) async {
    final size = await file.length();
    final extension = _extensionOf(file.name);
    String? error;
    if (!slot.accept.extensions.contains(extension)) {
      error = 'Berkas harus ${slot.accept.label}';
    } else if (size > kMaxRegistrationFileBytes) {
      error = 'Ukuran berkas maksimal 2 MB';
    }
    final isImage =
        error == null && FileAccept.image.extensions.contains(extension);
    final preview = isImage ? await file.readAsBytes() : null;

    if (!ref.mounted) return;
    state = state.copyWith(
      picked: {
        ...state.picked,
        slot.id: PickedSlotFile(
          file: file,
          size: size,
          preview: preview,
          error: error,
        ),
      },
    );
  }

  void removeFile(RequiredFile slot) {
    state = state.copyWith(picked: {...state.picked}..remove(slot.id));
  }

  Future<OprecSubmitResult> submit(OprecFormFields fields) async {
    if (state.isSubmitting) {
      return const OprecSubmitRejected('Pendaftaran sedang dikirim.');
    }
    final repository = ref.read(oprecRepositoryProvider);
    final files = state.picked.map(
      (slotId, picked) => MapEntry(slotId, picked.file),
    );
    final initial = this.initial;

    final Future<Registration> Function() request;
    if (initial == null) {
      request = () => repository.submitRegistration(
        post: post,
        name: fields.name.trim(),
        nim: fields.nim.trim(),
        prodi: fields.prodi.trim(),
        whatsapp: fields.whatsapp.trim(),
        motivation: fields.motivation.trim(),
        files: files,
      );
    } else {
      final name = _changed(fields.name, initial.name);
      final nim = _changed(fields.nim, initial.nim);
      final prodi = _changed(fields.prodi, initial.prodi);
      final whatsapp = _changed(fields.whatsapp, initial.whatsapp);
      final motivation = _changed(fields.motivation, initial.motivation);
      final nothingChanged =
          [name, nim, prodi, whatsapp, motivation].every((v) => v == null) &&
          files.isEmpty;
      if (nothingChanged) {
        return const OprecSubmitRejected(
          'Belum ada data yang diubah.',
          isError: false,
        );
      }
      request = () => repository.updateRegistration(
        initial.id,
        name: name,
        nim: nim,
        prodi: prodi,
        whatsapp: whatsapp,
        motivation: motivation,
        files: files.isEmpty ? null : files,
      );
    }

    final link = ref.keepAlive();
    state = state.copyWith(isSubmitting: true);
    try {
      final registration = await request().timeout(ApiConfig.uploadTimeout);
      ref.invalidate(myRegistrationsProvider);
      return OprecSubmitted(registration);
    } on RegistrationException catch (e) {
      return OprecSubmitRejected(e.message);
    } on TimeoutException {
      return const OprecSubmitRejected(
        'Server terlalu lama merespons. Coba lagi beberapa saat.',
      );
    } catch (_) {
      return const OprecSubmitRejected(
        'Terjadi kesalahan tak terduga. Coba lagi.',
      );
    } finally {
      state = state.copyWith(isSubmitting: false);
      link.close();
    }
  }

  static String? _changed(String text, String old) {
    final value = text.trim();
    return value == old ? null : value;
  }

  static String _extensionOf(String name) =>
      name.contains('.') ? name.split('.').last.toLowerCase() : '';
}

final oprecFormProvider = NotifierProvider.autoDispose
    .family<OprecFormViewModel, OprecFormState, OprecFormArgs>(
      OprecFormViewModel.new,
    );
