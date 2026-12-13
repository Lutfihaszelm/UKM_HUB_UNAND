import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import 'package:ukm_hub/config/api_config.dart';
import 'package:ukm_hub/data/repositories/oprec_repository.dart';
import 'package:ukm_hub/data/repositories/remote_oprec_repository.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';

/// Adapter palsu: mencatat request terakhir dan membalas sesuai [handler].
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    // Habiskan stream supaya FormData benar-benar dibaca seperti di server.
    await requestStream?.drain<void>();
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object payload, {int status = 200}) =>
    ResponseBody.fromString(
      jsonEncode(payload),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

(RemoteOprecRepository, _FakeAdapter) _repo(
  ResponseBody Function(RequestOptions options) handler,
) {
  final adapter = _FakeAdapter(handler);
  final dio = Dio(
    BaseOptions(
      baseUrl: 'http://localhost:3000/api/v1',
      headers: const {'Content-Type': 'application/json'},
    ),
  )..httpClientAdapter = adapter;
  return (
    RemoteOprecRepository(ApiClient(dio: dio, tokenReader: () => 't')),
    adapter,
  );
}

/// Bentuk Objek Oprec dari `formatOprecItem` di backend.
Map<String, dynamic> _oprecJson({
  String id = 'p1',
  String closeAt = '2030-02-28T16:59:59.000Z',
}) => {
  'id': id,
  'title': 'Open Recruitment Neo Telemetri',
  'description': 'Divisi programming dan multimedia.',
  'summary': 'Ringkasan',
  'ukm': <String, dynamic>{
    'id': 'u1',
    'name': 'Neo Telemetri',
    'logo_url': 'http://localhost:3000/uploads/logoneo.png',
  },
  'open_at': '2030-01-01T00:00:00.000Z',
  'close_at': closeAt,
  'poster_url': 'http://localhost:3000/uploads/poster.jpeg',
  'requirements': ['Mahasiswa aktif'],
  'terms': ['Data benar'],
  'required_files': [
    {'id': 'slot-ktm', 'label': 'KTM', 'accept': 'image', 'is_required': true},
    {'id': 'slot-cv', 'label': 'CV', 'accept': 'pdf', 'is_required': false},
  ],
  'is_closed': false,
  'my_registration': null,
};

/// Bentuk Objek Registration dari `fetchRegistrationObject` di backend.
Map<String, dynamic> _registrationJson({String status = 'menunggu'}) => {
  'id': 'r1',
  'post_id': 'p1',
  'full_name': 'Lutfi',
  'nim': '2411522013',
  'prodi': 'Sistem Informasi',
  'whatsapp': '081234567890',
  'motivation': 'Ingin belajar',
  'status': status,
  'files': [
    {
      'id': 'f1',
      'required_file_id': 'slot-ktm',
      'label': 'KTM',
      'name': 'ktm.jpg',
      'size_bytes': 1024,
      'mime': 'image/jpeg',
      'download_url': '/api/v1/registrations/r1/files/f1',
    },
  ],
  'can_modify': status == 'menunggu',
  'submitted_at': '2026-12-13T02:05:00.000Z',
  'updated_at': '2026-12-13T02:05:00.000Z',
  'cancelled_at': null,
  'post': {
    'id': 'p1',
    'title': 'Open Recruitment Neo Telemetri',
    'ukm_name': 'Neo Telemetri',
    'logo_url': 'http://localhost:3000/uploads/logoneo.png',
    'close_at': '2030-02-28T16:59:59.000Z',
  },
  'history': [
    {
      'from_status': null,
      'to_status': 'menunggu',
      'note': null,
      'changed_by': 'user',
      'changed_at': '2026-12-13T02:05:00.000Z',
    },
  ],
};

Map<String, dynamic> _error(
  String code,
  String message, [
  Map<String, String>? fields,
]) => {
  'error': {'code': code, 'message': message, 'fields': ?fields},
};

final _post = OprecPost(
  id: 'p1',
  ukmName: 'Neo Telemetri',
  title: 'Oprec',
  description: '',
  closeDate: DateTime(2030),
  logoUKM: null,
  requiredFiles: const [
    RequiredFile(id: 'slot-ktm', label: 'KTM', accept: FileAccept.image),
  ],
);

void main() {
  late Directory tmp;
  late XFile ktm;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('oprec_test');
    final file = File('${tmp.path}${Platform.pathSeparator}ktm.jpg')..writeAsBytesSync(Uint8List(1024));
    ktm = XFile(file.path);
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  group('OprecPost.fromJson', () {
    test('memetakan Objek Oprec dari server', () {
      final post = OprecPost.fromJson(_oprecJson());
      expect(post.id, 'p1');
      expect(post.ukmName, 'Neo Telemetri');
      expect(post.title, 'Open Recruitment Neo Telemetri');
      expect(post.logoUKM, 'http://localhost:3000/uploads/logoneo.png');
      expect(post.posterAsset, 'http://localhost:3000/uploads/poster.jpeg');
      expect(post.closeDate, DateTime.utc(2030, 2, 28, 16, 59, 59).toLocal());
      expect(post.requirements, ['Mahasiswa aktif']);
      expect(post.terms, ['Data benar']);
      expect(post.requiredFiles.map((f) => f.id), ['slot-ktm', 'slot-cv']);
      expect(post.requiredFiles.last.accept, FileAccept.pdf);
      expect(post.requiredFiles.last.isRequired, isFalse);
      expect(post.isClosed, isFalse);
    });

    test('field opsional kosong tidak membuat gagal', () {
      final json = _oprecJson()
        ..['description'] = null
        ..['poster_url'] = null
        ..['requirements'] = null
        ..['terms'] = null
        ..['required_files'] = null;
      (json['ukm'] as Map)['logo_url'] = null;
      final post = OprecPost.fromJson(json);
      expect(post.description, '');
      expect(post.posterAsset, isNull);
      expect(post.logoUKM, isNull);
      expect(post.requirements, isEmpty);
      expect(post.requiredFiles, isEmpty);
    });
  });

  group('RemoteOprecRepository', () {
    test('fetchOprecPosts mengirim status dan membaca daftar', () async {
      final (repo, adapter) = _repo(
        (_) => _json({
          'data': [_oprecJson(), _oprecJson(id: 'p2')],
          'meta': {'page': 1, 'limit': 50, 'total': 2},
        }),
      );

      final posts = await repo.fetchOprecPosts(status: OprecListStatus.closed);

      expect(adapter.last!.method, 'GET');
      expect(adapter.last!.path, '/oprec');
      expect(adapter.last!.queryParameters['status'], 'closed');
      expect(adapter.last!.headers['Authorization'], 'Bearer t');
      expect(posts.map((p) => p.id), ['p1', 'p2']);
    });

    test('fetchOprecPosts tanpa status tidak mengirim query status', () async {
      final (repo, adapter) = _repo((_) => _json({'data': <Object>[]}));
      await repo.fetchOprecPosts();
      expect(adapter.last!.queryParameters.containsKey('status'), isFalse);
    });

    test(
      'submitRegistration mengirim multipart dengan files[<slot>]',
      () async {
        final (repo, adapter) = _repo(
          (_) => _json({'data': _registrationJson()}, status: 201),
        );

        final reg = await repo.submitRegistration(
          post: _post,
          name: 'Lutfi',
          nim: '2411522013',
          prodi: 'Sistem Informasi',
          whatsapp: '081234567890',
          motivation: 'Ingin belajar',
          files: {'slot-ktm': ktm},
        );

        final req = adapter.last!;
        expect(req.method, 'POST');
        expect(req.path, '/oprec/p1/registrations');
        expect(
          req.headers[Headers.contentTypeHeader],
          startsWith('multipart/form-data; boundary='),
        );
        final form = req.data as FormData;
        expect(Map.fromEntries(form.fields), {
          'full_name': 'Lutfi',
          'nim': '2411522013',
          'prodi': 'Sistem Informasi',
          'whatsapp': '081234567890',
          'motivation': 'Ingin belajar',
        });
        expect(form.files.single.key, 'files[slot-ktm]');
        expect(form.files.single.value.filename, 'ktm.jpg');
        expect(reg.status, RegistrationStatus.menunggu);
      },
    );

    // Regresi: unggahan beberapa berkas lewat data seluler bisa lebih dari
    // 15 detik; dulu terputus dan tampil "Tidak dapat terhubung ke server".
    test('unggahan berkas memakai batas waktu panjang, request biasa tidak',
        () async {
      final (repo, adapter) =
          _repo((_) => _json({'data': _registrationJson()}, status: 201));

      await repo.submitRegistration(
        post: _post,
        name: 'Lutfi',
        nim: '2411522013',
        prodi: 'Sistem Informasi',
        whatsapp: '081234567890',
        motivation: 'Ingin belajar',
        files: {'slot-ktm': ktm},
      );
      expect(adapter.last!.sendTimeout, ApiConfig.uploadTimeout);
      expect(adapter.last!.receiveTimeout, ApiConfig.uploadTimeout);

      await repo.cancelRegistration('r1');
      expect(adapter.last!.sendTimeout, isNot(ApiConfig.uploadTimeout));
    });

    test('batas waktu kirim habis menjadi OprecNetworkException', () async {
      final (repo, _) = _repo(
        (options) => throw DioException(
          requestOptions: options,
          type: DioExceptionType.sendTimeout,
        ),
      );
      await expectLater(
        repo.submitRegistration(
          post: _post,
          name: 'Lutfi',
          nim: '2411522013',
          prodi: 'SI',
          whatsapp: '081234567890',
          motivation: 'x',
          files: {'slot-ktm': ktm},
        ),
        throwsA(isA<OprecNetworkException>().having((e) => e.message,
            'message', startsWith('Tidak dapat terhubung ke server'))),
      );
    });

    test('updateRegistration hanya mengirim field yang berubah', () async {
      final (repo, adapter) = _repo(
        (_) => _json({'data': _registrationJson()}),
      );

      await repo.updateRegistration('r1', motivation: 'Motivasi baru');

      final req = adapter.last!;
      expect(req.method, 'PATCH');
      expect(req.path, '/registrations/r1');
      final form = req.data as FormData;
      expect(Map.fromEntries(form.fields), {'motivation': 'Motivasi baru'});
      expect(form.files, isEmpty);
    });

    test('fetchRegistration membaca ringkasan post dan riwayat', () async {
      final (repo, adapter) = _repo(
        (_) => _json({'data': _registrationJson(status: 'seleksi')}),
      );

      final reg = await repo.fetchRegistration('r1');

      expect(adapter.last!.path, '/registrations/r1');
      expect(reg.status, RegistrationStatus.seleksi);
      expect(reg.canModify, isFalse);
      expect(reg.post!.ukmName, 'Neo Telemetri');
      expect(reg.history.single.toStatus, RegistrationStatus.menunggu);
      expect(reg.files.single.name, 'ktm.jpg');
    });

    test('fetchMyRegistrations membaca daftar', () async {
      final (repo, adapter) = _repo(
        (_) => _json({
          'data': [_registrationJson()],
          'meta': {'page': 1, 'limit': 50, 'total': 1},
        }),
      );
      final list = await repo.fetchMyRegistrations();
      expect(adapter.last!.path, '/registrations');
      expect(list.single.id, 'r1');
    });

    test('cancelRegistration menerima 204 tanpa isi', () async {
      final (repo, adapter) = _repo((_) => ResponseBody.fromString('', 204));
      await repo.cancelRegistration('r1');
      expect(adapter.last!.method, 'DELETE');
      expect(adapter.last!.path, '/registrations/r1');
    });

    test(
      'error 409 menjadi RegistrationException dengan pesan server',
      () async {
        final (repo, _) = _repo(
          (_) => _json(
            _error(
              'ALREADY_REGISTERED',
              'Kamu sudah terdaftar pada oprec ini.',
            ),
            status: 409,
          ),
        );
        await expectLater(
          repo.submitRegistration(
            post: _post,
            name: 'Lutfi',
            nim: '2411522013',
            prodi: 'SI',
            whatsapp: '081234567890',
            motivation: 'x',
            files: {'slot-ktm': ktm},
          ),
          throwsA(
            isA<RegistrationException>().having(
              (e) => e.message,
              'message',
              'Kamu sudah terdaftar pada oprec ini.',
            ),
          ),
        );
      },
    );

    test('error validasi memakai pesan field pertama', () async {
      final (repo, _) = _repo(
        (_) => _json(
          _error('VALIDATION_ERROR', 'Data pendaftaran belum valid.', {
            'nim': 'NIM harus 10 digit angka',
          }),
          status: 422,
        ),
      );
      await expectLater(
        repo.updateRegistration('r1', nim: '123'),
        throwsA(
          isA<RegistrationException>().having(
            (e) => e.message,
            'message',
            'NIM harus 10 digit angka',
          ),
        ),
      );
    });
  });
}
