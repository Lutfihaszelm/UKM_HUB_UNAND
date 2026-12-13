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

  bool get isClosed => DateTime.now().isAfter(closeDate);
}
