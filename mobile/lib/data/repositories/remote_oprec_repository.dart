import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import 'package:ukm_hub/data/repositories/oprec_repository.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';

/// Endpoint 19 sampai 25 di `docs/api-contract.md`.
class RemoteOprecRepository implements OprecRepository {
  const RemoteOprecRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<OprecPost>> fetchOprecPosts({OprecListStatus? status}) => _guard(
    () async {
      final body = await _client.getJson(
        '/oprec',
        queryParameters: {
          if (status != null) 'status': status.name,
          'limit': 50,
        },
      );
      return (body['data'] as List)
          .map((e) => _post(e as Map<String, dynamic>))
          .toList();
    },
  );

  @override
  Future<OprecPost> fetchOprecPost(String postId) => _guard(() async {
    final body = await _client.getJson('/oprec/$postId');
    return _post(body['data'] as Map<String, dynamic>);
  });

  @override
  Future<Registration> submitRegistration({
    required OprecPost post,
    required String name,
    required String nim,
    required String prodi,
    required String whatsapp,
    required String motivation,
    required Map<String, XFile> files,
  }) => _guard(() async {
    final body = await _client.postJson(
      '/oprec/${post.id}/registrations',
      data: await _form({
        'full_name': name,
        'nim': nim,
        'prodi': prodi,
        'whatsapp': whatsapp,
        'motivation': motivation,
      }, files),
    );
    return _registration(body);
  });

  @override
  Future<List<Registration>> fetchMyRegistrations() => _guard(() async {
    final body = await _client.getJson(
      '/registrations',
      queryParameters: {'limit': 50},
    );
    return (body['data'] as List)
        .map((e) => Registration.fromJson(e as Map<String, dynamic>))
        .toList();
  });

  @override
  Future<Registration> fetchRegistration(String id) => _guard(
    () async => _registration(await _client.getJson('/registrations/$id')),
  );

  @override
  Future<Registration> updateRegistration(
    String id, {
    String? name,
    String? nim,
    String? prodi,
    String? whatsapp,
    String? motivation,
    Map<String, XFile>? files,
  }) => _guard(() async {
    final body = await _client.patchJson(
      '/registrations/$id',
      data: await _form({
        'full_name': ?name,
        'nim': ?nim,
        'prodi': ?prodi,
        'whatsapp': ?whatsapp,
        'motivation': ?motivation,
      }, files ?? const {}),
    );
    return _registration(body);
  });

  @override
  Future<void> cancelRegistration(String id) =>
      _guard(() => _client.deleteJson('/registrations/$id'));

  Future<FormData> _form(
    Map<String, String> fields,
    Map<String, XFile> files,
  ) async {
    final form = FormData.fromMap(fields);
    for (final entry in files.entries) {
      form.files.add(
        MapEntry(
          'files[${entry.key}]',
          await MultipartFile.fromFile(
            entry.value.path,
            filename: entry.value.name,
          ),
        ),
      );
    }
    return form;
  }

  Registration _registration(Map<String, dynamic> body) =>
      Registration.fromJson(body['data'] as Map<String, dynamic>);

  OprecPost _post(Map<String, dynamic> json) {
    final ukm = json['ukm'] as Map<String, dynamic>;
    return OprecPost(
      id: json['id'] as String,
      ukmName: ukm['name'] as String,
      logoUKM: ukm['logo_url'] as String?,
      posterAsset: json['poster_url'] as String?,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      closeDate: DateTime.parse(json['close_at'] as String).toLocal(),
      requirements: (json['requirements'] as List? ?? const []).cast<String>(),
      requiredFiles: (json['required_files'] as List? ?? const [])
          .map((e) => RequiredFile.fromJson(e as Map<String, dynamic>))
          .toList(),
      terms: (json['terms'] as List? ?? const []).cast<String>(),
    );
  }

  /// Layar Modul 3 hanya mengenal [RegistrationException].
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ApiException catch (error) {
      throw RegistrationException(
        error.fields.isEmpty ? error.message : error.fields.values.first,
      );
    }
  }
}
