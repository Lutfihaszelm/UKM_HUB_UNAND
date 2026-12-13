import 'package:image_picker/image_picker.dart' show XFile;
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';

class RegistrationException implements Exception {
  final String message;
  const RegistrationException(this.message);
}

class OprecNetworkException extends RegistrationException {
  const OprecNetworkException(super.message);
}

enum OprecListStatus {
  open,

  closed,
}

abstract class OprecRepository {
  Future<List<OprecPost>> fetchOprecPosts({OprecListStatus? status});

  Future<OprecPost> fetchOprecPost(String postId);

  Future<Registration> submitRegistration({
    required OprecPost post,
    required String name,
    required String nim,
    required String prodi,
    required String whatsapp,
    required String motivation,
    required Map<String, XFile> files,
  });

  Future<List<Registration>> fetchMyRegistrations();

  Future<Registration> fetchRegistration(String id);

  Future<Registration> updateRegistration(
    String id, {
    String? name,
    String? nim,
    String? prodi,
    String? whatsapp,
    String? motivation,
    Map<String, XFile>? files,
  });

  Future<void> cancelRegistration(String id);
}
