import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/data/repositories/fake_oprec_repository.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/ui/oprec/view_models/oprec_detail_view_model.dart';
import 'package:ukm_hub/ui/oprec/view_models/oprec_form_view_model.dart';

final _post = OprecPost(
  id: 'oprec-aiesec',
  ukmName: 'AIESEC',
  logoUKM: null,
  title: 'Join AIESEC 2030',
  description: 'Organisasi kepemudaan internasional.',
  closeDate: DateTime(2030, 8, 17),
  requiredFiles: const [
    RequiredFile(id: 'ktm', label: 'KTM', accept: FileAccept.image),
    RequiredFile(
      id: 'cv',
      label: 'CV',
      accept: FileAccept.pdf,
      isRequired: false,
    ),
  ],
);

const OprecFormFields _fields = (
  name: 'Nama Mahasiswa',
  nim: '2411520000',
  prodi: 'Sistem Informasi',
  whatsapp: '081234567890',
  motivation: 'Saya ingin belajar dan berkontribusi.',
);

XFile _file(String name, int bytes) =>
    XFile.fromData(Uint8List(bytes), path: name);

RequiredFile _slot(String id) =>
    _post.requiredFiles.firstWhere((slot) => slot.id == id);

ProviderContainer _container(FakeOprecRepository repo) =>
    ProviderContainer.test(
      overrides: [oprecRepositoryProvider.overrideWithValue(repo)],
    );

FakeOprecRepository _repo() =>
    FakeOprecRepository(latency: Duration.zero, posts: [_post]);

OprecFormViewModel _form(ProviderContainer container, {Registration? initial}) {
  final provider = oprecFormProvider((post: _post, initial: initial));
  container.listen(provider, (_, _) {});
  return container.read(provider.notifier);
}

Future<Registration> _register(FakeOprecRepository repo) =>
    repo.submitRegistration(
      post: _post,
      name: _fields.name,
      nim: _fields.nim,
      prodi: _fields.prodi,
      whatsapp: _fields.whatsapp,
      motivation: _fields.motivation,
      files: {'ktm': _file('ktm.jpg', 1024)},
    );

void main() {
  group('OprecFormViewModel', () {
    test('slot wajib kosong membuat form belum bisa dikirim', () {
      final form = _form(_container(_repo()));

      expect(form.slotError(_slot('ktm')), 'Berkas wajib diunggah');
      expect(form.slotError(_slot('cv')), isNull);
      expect(form.canSubmit(_fields), isFalse);
    });

    test('berkas valid dilampirkan beserta pratinjau gambar', () async {
      final form = _form(_container(_repo()));

      await form.attachFile(_slot('ktm'), _file('ktm.jpg', 1024));

      final picked = form.state.picked['ktm']!;
      expect(picked.error, isNull);
      expect(picked.preview, isNotNull);
      expect(form.slotError(_slot('ktm')), isNull);
      expect(form.canSubmit(_fields), isTrue);
    });

    test('berkas salah jenis atau lebih dari 2 MB ditolak', () async {
      final form = _form(_container(_repo()));

      await form.attachFile(_slot('ktm'), _file('ktm.pdf', 1024));
      expect(form.slotError(_slot('ktm')), 'Berkas harus JPG atau PNG');

      await form.attachFile(
        _slot('ktm'),
        _file('ktm.jpg', kMaxRegistrationFileBytes + 1),
      );
      expect(form.slotError(_slot('ktm')), 'Ukuran berkas maksimal 2 MB');
      expect(form.canSubmit(_fields), isFalse);
    });

    test('berkas opsional bisa dihapus lagi', () async {
      final form = _form(_container(_repo()));

      await form.attachFile(_slot('cv'), _file('cv.pdf', 1024));
      expect(form.state.picked.containsKey('cv'), isTrue);

      form.removeFile(_slot('cv'));
      expect(form.state.picked.containsKey('cv'), isFalse);
    });

    test('kirim pendaftaran baru lalu detail oprec ikut mengenalinya', () async {
      final container = _container(_repo());
      final detail = oprecDetailProvider(_post.id);
      container.listen(detail, (_, _) {});
      expect(await container.read(detail.future), isNull);

      final form = _form(container);
      await form.attachFile(_slot('ktm'), _file('ktm.jpg', 1024));
      final result = await form.submit(_fields);

      expect(result, isA<OprecSubmitted>());
      expect(form.state.isSubmitting, isFalse);
      final registration = await container.read(detail.future);
      expect(registration?.postId, _post.id);
      expect(registration?.status, RegistrationStatus.menunggu);
    });

    test('mendaftar dua kali memakai pesan error dari repository', () async {
      final repo = _repo();
      await _register(repo);
      final form = _form(_container(repo));

      await form.attachFile(_slot('ktm'), _file('ktm.jpg', 1024));
      final result = await form.submit(_fields);

      expect(result, isA<OprecSubmitRejected>());
      final rejected = result as OprecSubmitRejected;
      expect(rejected.message, 'Kamu sudah mendaftar di open recruitment ini.');
      expect(rejected.isError, isTrue);
    });

    test('mode ubah tanpa perubahan tidak mengirim apa pun', () async {
      final repo = _repo();
      final initial = await _register(repo);
      final form = _form(_container(repo), initial: initial);

      expect(form.isEdit, isTrue);
      expect(form.existingFileName('ktm'), 'ktm.jpg');
      expect(form.slotError(_slot('ktm')), isNull);

      final result = await form.submit(_fields);
      expect(result, isA<OprecSubmitRejected>());
      final rejected = result as OprecSubmitRejected;
      expect(rejected.message, 'Belum ada data yang diubah.');
      expect(rejected.isError, isFalse);
    });

    test('mode ubah hanya mengirim field yang berubah', () async {
      final repo = _repo();
      final initial = await _register(repo);
      final form = _form(_container(repo), initial: initial);

      final result = await form.submit((
        name: _fields.name,
        nim: _fields.nim,
        prodi: 'Teknik Komputer',
        whatsapp: _fields.whatsapp,
        motivation: _fields.motivation,
      ));

      expect(result, isA<OprecSubmitted>());
      final updated = (result as OprecSubmitted).registration;
      expect(updated.prodi, 'Teknik Komputer');
      expect(updated.name, _fields.name);
    });
  });

  group('OprecDetailViewModel', () {
    test('mengabaikan pendaftaran yang sudah dibatalkan', () async {
      final repo = _repo();
      final registration = await _register(repo);
      await repo.cancelRegistration(registration.id);
      final container = _container(repo);
      final detail = oprecDetailProvider(_post.id);
      container.listen(detail, (_, _) {});

      expect(await container.read(detail.future), isNull);
    });

    test('gagal memuat pendaftaran tidak membuat layar error', () async {
      final container = _container(
        FakeOprecRepository(
          latency: Duration.zero,
          simulateNetworkError: true,
          posts: [_post],
        ),
      );
      final detail = oprecDetailProvider(_post.id);
      container.listen(detail, (_, _) {});

      expect(await container.read(detail.future), isNull);
      expect(container.read(detail).hasError, isFalse);
    });
  });
}
