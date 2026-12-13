import 'package:image_picker/image_picker.dart' show XFile;
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';

/// Error yang pesannya aman ditampilkan langsung ke user.
class RegistrationException implements Exception {
  final String message;
  const RegistrationException(this.message);
}

/// Gagal karena HP tidak bisa terhubung ke server (bukan ditolak server).
/// Hanya error jenis ini yang membuat `CachedOprecRepository` beralih ke data
/// tersimpan di SQLite. Turunan [RegistrationException], jadi layar yang
/// menampilkan pesannya tidak perlu diubah.
class OprecNetworkException extends RegistrationException {
  const OprecNetworkException(super.message);
}

/// Filter daftar oprec, sama dengan query `status` di GET /oprec.
enum OprecListStatus {
  /// Sudah dibuka dan belum lewat `close_at`.
  open,

  /// Sudah lewat `close_at`.
  closed,
}

/// Pintu tunggal layar oprec ke data. Implementasinya bisa data palsu atau
/// API; layar tidak perlu tahu bedanya.
abstract class OprecRepository {
  /// GET /oprec?status=open|closed; [status] null berarti semua.
  Future<List<OprecPost>> fetchOprecPosts({OprecListStatus? status});

  /// GET /oprec/{post_id}
  Future<OprecPost> fetchOprecPost(String postId);

  /// POST /oprec/{post_id}/registrations. [files] berkunci [RequiredFile.id];
  /// semua slot yang wajib harus terisi.
  Future<Registration> submitRegistration({
    required OprecPost post,
    required String name,
    required String nim,
    required String prodi,
    required String whatsapp,
    required String motivation,
    required Map<String, XFile> files,
  });

  /// GET /registrations (terbaru lebih dulu, termasuk yang dibatalkan)
  Future<List<Registration>> fetchMyRegistrations();

  /// GET /registrations/{id}, lengkap dengan riwayat status
  Future<Registration> fetchRegistration(String id);

  /// PATCH /registrations/{id}; field null berarti tidak diubah, dan [files]
  /// hanya mengganti slot yang ada di dalamnya.
  Future<Registration> updateRegistration(
    String id, {
    String? name,
    String? nim,
    String? prodi,
    String? whatsapp,
    String? motivation,
    Map<String, XFile>? files,
  });

  /// DELETE /registrations/{id}; status menjadi dibatalkan, data tidak dihapus.
  Future<void> cancelRegistration(String id);
}
