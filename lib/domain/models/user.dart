/// Referensi UKM yang dikelola oleh pengurus (`managed_ukm` pada `/me` & login).
class ManagedUkmRef {
  const ManagedUkmRef({
    required this.id,
    required this.name,
  });

  final String id;
  final String name;

  factory ManagedUkmRef.fromJson(Map<String, dynamic> json) {
    return ManagedUkmRef(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
      };
}

/// Mahasiswa (User) model per PRD section 2.5 & `docs/api-contract.md`.
/// Satu jenis akun untuk seluruh pengguna; hak kelola UKM ditentukan
/// lewat relasi kepengurusan (`managed_ukm`).
class User {
  const User({
    required this.id,
    required this.nama,
    required this.nim,
    required this.email,
    required this.noHp,
    this.isSuperadmin = false,
    this.managedUkm = const [],
  });

  final String id;
  final String nama;
  final String nim;
  final String email;
  final String noHp;
  final bool isSuperadmin;
  final List<ManagedUkmRef> managedUkm;

  factory User.fromJson(Map<String, dynamic> json) {
    final rawManaged = json['managed_ukm'];
    return User(
      id: (json['id'] ?? '').toString(),
      nama: (json['nama'] ?? '').toString(),
      nim: (json['nim'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      noHp: (json['no_hp'] ?? '').toString(),
      isSuperadmin: json['is_superadmin'] as bool? ?? false,
      managedUkm: rawManaged is List
          ? rawManaged
                .whereType<Map>()
                .map((m) => ManagedUkmRef.fromJson(Map<String, dynamic>.from(m)))
                .toList(growable: false)
          : const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nama': nama,
      'nim': nim,
      'email': email,
      'no_hp': noHp,
      'is_superadmin': isSuperadmin,
      'managed_ukm': managedUkm.map((m) => m.toJson()).toList(),
    };
  }
}
