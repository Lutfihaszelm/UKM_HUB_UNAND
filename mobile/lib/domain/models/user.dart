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

class User {
  const User({
    required this.id,
    required this.nama,
    required this.nim,
    required this.email,
    required this.noHp,
    this.avatarUrl,
    this.isSuperadmin = false,
    this.managedUkm = const [],
  });

  final String id;
  final String nama;
  final String nim;
  final String email;
  final String noHp;

  final String? avatarUrl;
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
      avatarUrl: _nonEmpty(json['avatar_url']),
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
      'avatar_url': avatarUrl,
      'is_superadmin': isSuperadmin,
      'managed_ukm': managedUkm.map((m) => m.toJson()).toList(),
    };
  }

  static String? _nonEmpty(Object? value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }
}
