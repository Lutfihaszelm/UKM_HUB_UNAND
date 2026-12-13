import 'dart:convert';

/// Status pendaftaran oprec. Sebelumnya berupa String bebas ('Menunggu'),
/// sekarang enum agar tidak ada salah ketik dan mudah dipakai untuk notifikasi.
/// Nama enum sama persis dengan nilai `registration_status` di server.
enum RegistrationStatus {
  menunggu('Menunggu'),
  seleksi('Seleksi Berkas'),
  wawancara('Wawancara'),
  diterima('Diterima'),
  ditolak('Ditolak'),
  dibatalkan('Dibatalkan');

  final String label;
  const RegistrationStatus(this.label);

  /// Ubah string dari server (mis. 'seleksi') ke enum.
  static RegistrationStatus fromServer(String value) =>
      RegistrationStatus.values.firstWhere(
        (status) => status.name == value,
        orElse: () =>
            throw FormatException('Status pendaftaran tidak dikenal: $value'),
      );
}

/// Satu baris riwayat status (`oprec_status_history`), termasuk saat dibuat.
class StatusChange {
  final RegistrationStatus? fromStatus; // null untuk baris pertama
  final RegistrationStatus toStatus;
  final String? note;
  final String changedBy; // 'mahasiswa' atau 'admin'
  final DateTime changedAt;

  const StatusChange({
    required this.fromStatus,
    required this.toStatus,
    this.note,
    required this.changedBy,
    required this.changedAt,
  });

  factory StatusChange.fromJson(Map<String, dynamic> json) {
    final from = json['from_status'] as String?;
    return StatusChange(
      fromStatus: from == null ? null : RegistrationStatus.fromServer(from),
      toStatus: RegistrationStatus.fromServer(json['to_status'] as String),
      note: json['note'] as String?,
      changedBy: json['changed_by'] as String,
      changedAt: DateTime.parse(json['changed_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'from_status': fromStatus?.name,
        'to_status': toStatus.name,
        'note': note,
        'changed_by': changedBy,
        'changed_at': changedAt.toUtc().toIso8601String(),
      };
}

/// Satu berkas yang sudah dikirim untuk satu slot [RequiredFile].
class RegistrationFile {
  final String requiredFileId;
  final String label; // mis. 'Pas Foto', disalin dari slot oprec
  final String name;
  final int sizeBytes;
  final String mime;

  const RegistrationFile({
    required this.requiredFileId,
    required this.label,
    required this.name,
    required this.sizeBytes,
    required this.mime,
  });

  factory RegistrationFile.fromJson(Map<String, dynamic> json) =>
      RegistrationFile(
        requiredFileId: json['required_file_id'] as String,
        label: json['label'] as String,
        name: json['name'] as String,
        sizeBytes: json['size_bytes'] as int,
        mime: json['mime'] as String,
      );

  Map<String, dynamic> toJson() => {
        'required_file_id': requiredFileId,
        'label': label,
        'name': name,
        'size_bytes': sizeBytes,
        'mime': mime,
      };
}

/// Ringkasan postingan oprec yang ikut dikirim `GET /registrations` dan
/// `GET /registrations/{id}` (field `post`), untuk layar Pendaftaran Saya.
class RegistrationPost {
  final String id;
  final String title;
  final String ukmName;

  /// URL logo dari server; pada data palsu berisi path aset lokal.
  final String? logoUrl;
  final DateTime closeAt;

  const RegistrationPost({
    required this.id,
    required this.title,
    required this.ukmName,
    required this.logoUrl,
    required this.closeAt,
  });

  factory RegistrationPost.fromJson(Map<String, dynamic> json) =>
      RegistrationPost(
        id: json['id'] as String,
        title: json['title'] as String,
        ukmName: json['ukm_name'] as String,
        logoUrl: json['logo_url'] as String?,
        closeAt: DateTime.parse(json['close_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'ukm_name': ukmName,
        'logo_url': logoUrl,
        'close_at': closeAt.toUtc().toIso8601String(),
      };
}

class Registration {
  final String id;
  final String postId;
  final String name;
  final String nim;
  final String prodi;
  final String whatsapp;
  final String motivation;
  final List<RegistrationFile> files;
  final RegistrationStatus status;

  /// Boleh edit / batal: status masih menunggu dan oprec belum ditutup.
  /// Dihitung server, jadi layar cukup membaca nilai ini.
  final bool canModify;
  final DateTime createdAt; // submitted_at
  final DateTime updatedAt;
  final DateTime? cancelledAt;

  /// Kosong pada daftar; terisi pada detail (GET /registrations/{id}).
  final List<StatusChange> history;

  /// Ringkasan oprec; hanya ada pada GET /registrations dan detailnya.
  final RegistrationPost? post;

  const Registration({
    required this.id,
    required this.postId,
    required this.name,
    required this.nim,
    required this.prodi,
    required this.whatsapp,
    required this.motivation,
    required this.files,
    required this.status,
    required this.canModify,
    required this.createdAt,
    required this.updatedAt,
    this.cancelledAt,
    this.history = const [],
    this.post,
  });

  factory Registration.fromJson(Map<String, dynamic> json) {
    final cancelledAt = json['cancelled_at'] as String?;
    final history = json['history'] as List<dynamic>? ?? const [];
    final files = json['files'] as List<dynamic>;
    final post = json['post'] as Map<String, dynamic>?;
    return Registration(
      id: json['id'] as String,
      postId: json['post_id'] as String,
      name: json['full_name'] as String,
      nim: json['nim'] as String,
      prodi: json['prodi'] as String,
      whatsapp: json['whatsapp'] as String,
      motivation: json['motivation'] as String,
      files: files
          .map((e) => RegistrationFile.fromJson(e as Map<String, dynamic>))
          .toList(),
      status: RegistrationStatus.fromServer(json['status'] as String),
      canModify: json['can_modify'] as bool,
      createdAt: DateTime.parse(json['submitted_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      cancelledAt: cancelledAt == null ? null : DateTime.parse(cancelledAt),
      history: history
          .map((e) => StatusChange.fromJson(e as Map<String, dynamic>))
          .toList(),
      post: post == null ? null : RegistrationPost.fromJson(post),
    );
  }

  /// Satu baris tabel SQLite `registrations` (cache offline). Kolom biasa
  /// untuk yang dipakai menyaring dan mengurutkan; berkas, riwayat status, dan
  /// ringkasan postingan disimpan sebagai teks JSON.
  Map<String, Object?> toMap() => {
        'id': id,
        'post_id': postId,
        'full_name': name,
        'nim': nim,
        'prodi': prodi,
        'whatsapp': whatsapp,
        'motivation': motivation,
        'status': status.name,
        'can_modify': canModify ? 1 : 0,
        'submitted_at': createdAt.toUtc().millisecondsSinceEpoch,
        'updated_at': updatedAt.toUtc().millisecondsSinceEpoch,
        'cancelled_at': cancelledAt?.toUtc().millisecondsSinceEpoch,
        'files': jsonEncode(files.map((f) => f.toJson()).toList()),
        'history': jsonEncode(history.map((h) => h.toJson()).toList()),
        'post': post == null ? null : jsonEncode(post!.toJson()),
      };

  /// Kebalikan [toMap]: membangun ulang objek dari satu baris SQLite.
  factory Registration.fromMap(Map<String, Object?> map) {
    DateTime time(Object? ms) =>
        DateTime.fromMillisecondsSinceEpoch(ms! as int, isUtc: true);
    final post = map['post'] as String?;
    return Registration(
      id: map['id']! as String,
      postId: map['post_id']! as String,
      name: map['full_name']! as String,
      nim: map['nim']! as String,
      prodi: map['prodi']! as String,
      whatsapp: map['whatsapp']! as String,
      motivation: map['motivation']! as String,
      status: RegistrationStatus.fromServer(map['status']! as String),
      canModify: map['can_modify'] == 1,
      createdAt: time(map['submitted_at']),
      updatedAt: time(map['updated_at']),
      cancelledAt:
          map['cancelled_at'] == null ? null : time(map['cancelled_at']),
      files: (jsonDecode(map['files']! as String) as List)
          .map((e) => RegistrationFile.fromJson(e as Map<String, dynamic>))
          .toList(),
      history: (jsonDecode(map['history']! as String) as List)
          .map((e) => StatusChange.fromJson(e as Map<String, dynamic>))
          .toList(),
      post: post == null
          ? null
          : RegistrationPost.fromJson(jsonDecode(post) as Map<String, dynamic>),
    );
  }

  Registration copyWith({
    String? name,
    String? nim,
    String? prodi,
    String? whatsapp,
    String? motivation,
    List<RegistrationFile>? files,
    RegistrationStatus? status,
    bool? canModify,
    DateTime? updatedAt,
    DateTime? cancelledAt,
    List<StatusChange>? history,
    RegistrationPost? post,
  }) {
    return Registration(
      id: id,
      postId: postId,
      name: name ?? this.name,
      nim: nim ?? this.nim,
      prodi: prodi ?? this.prodi,
      whatsapp: whatsapp ?? this.whatsapp,
      motivation: motivation ?? this.motivation,
      files: files ?? this.files,
      status: status ?? this.status,
      canModify: canModify ?? this.canModify,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      cancelledAt: cancelledAt ?? this.cancelledAt,
      history: history ?? this.history,
      post: post ?? this.post,
    );
  }
}
