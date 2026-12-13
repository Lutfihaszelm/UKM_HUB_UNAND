import 'dart:convert';

/// Jenis berkas yang diterima satu slot unggah.
enum FileAccept {
  image(['jpg', 'jpeg', 'png'], 'JPG atau PNG'),
  pdf(['pdf'], 'PDF'),
  any(['pdf', 'jpg', 'jpeg', 'png'], 'PDF, JPG, atau PNG');

  final List<String> extensions;
  final String label;
  const FileAccept(this.extensions, this.label);

  /// Slot gambar boleh diisi langsung dari kamera.
  bool get allowsCamera => this != FileAccept.pdf;

  static FileAccept fromServer(String value) => FileAccept.values.firstWhere(
        (accept) => accept.name == value,
        orElse: () => throw FormatException('Jenis berkas tidak dikenal: $value'),
      );
}

/// Satu berkas yang diminta oprec (mis. Pas Foto, KTM). Ditentukan admin
/// per oprec; form menampilkan satu slot unggah untuk tiap item.
class RequiredFile {
  final String id;
  final String label;
  final FileAccept accept;
  final bool isRequired;

  const RequiredFile({
    required this.id,
    required this.label,
    required this.accept,
    this.isRequired = true,
  });

  factory RequiredFile.fromJson(Map<String, dynamic> json) => RequiredFile(
        id: json['id'] as String,
        label: json['label'] as String,
        accept: FileAccept.fromServer(json['accept'] as String),
        isRequired: json['is_required'] as bool,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'accept': accept.name,
        'is_required': isRequired,
      };
}

class OprecPost {
  final String id;
  final String ukmName;
  final String title;
  final String description;
  final DateTime closeDate;
  final String? logoUKM;
  final String? posterAsset;
  final List<String> requirements; // kartu Syarat Pendaftaran
  final List<RequiredFile> requiredFiles; // kartu Berkas yang diunggah
  final List<String> terms; // kartu Syarat dan Ketentuan Berlaku

  const OprecPost({
    required this.id,
    required this.ukmName,
    required this.title,
    required this.description,
    required this.closeDate,
    required this.logoUKM,
    this.posterAsset,
    this.requirements = const [],
    this.requiredFiles = const [],
    this.terms = const [],
  });

  /// Objek Oprec dari `GET /oprec` dan `GET /oprec/{post_id}`.
  ///
  /// `logo_url` dan `poster_url` dari server berupa URL; [logoUKM] dan
  /// [posterAsset] menampung path aset (data dummy) maupun URL, dan keduanya
  /// ditampilkan lewat `AppImage`.
  factory OprecPost.fromJson(Map<String, dynamic> json) {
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

  /// Satu baris tabel SQLite `oprec_posts` (cache offline). Tanggal disimpan
  /// sebagai milidetik UTC supaya bisa dibandingkan di query; daftar
  /// bersarang disimpan sebagai teks JSON karena SQLite tidak punya array.
  Map<String, Object?> toMap() => {
        'id': id,
        'ukm_name': ukmName,
        'title': title,
        'description': description,
        'close_at': closeDate.toUtc().millisecondsSinceEpoch,
        'logo_url': logoUKM,
        'poster_url': posterAsset,
        'requirements': jsonEncode(requirements),
        'required_files':
            jsonEncode(requiredFiles.map((f) => f.toJson()).toList()),
        'terms': jsonEncode(terms),
      };

  /// Kebalikan [toMap]: membangun ulang objek dari satu baris SQLite.
  factory OprecPost.fromMap(Map<String, Object?> map) => OprecPost(
        id: map['id']! as String,
        ukmName: map['ukm_name']! as String,
        title: map['title']! as String,
        description: map['description']! as String,
        closeDate: DateTime.fromMillisecondsSinceEpoch(
          map['close_at']! as int,
          isUtc: true,
        ).toLocal(),
        logoUKM: map['logo_url'] as String?,
        posterAsset: map['poster_url'] as String?,
        requirements:
            (jsonDecode(map['requirements']! as String) as List).cast<String>(),
        requiredFiles: (jsonDecode(map['required_files']! as String) as List)
            .map((e) => RequiredFile.fromJson(e as Map<String, dynamic>))
            .toList(),
        terms: (jsonDecode(map['terms']! as String) as List).cast<String>(),
      );

  bool get isClosed => DateTime.now().isAfter(closeDate);
}
