import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'package:ukm_hub/data/repositories/oprec_repository.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';

typedef Cached<T> = ({T data, DateTime cachedAt});

class OprecDatabase {
  OprecDatabase._(this._factory, this._path);

  static final OprecDatabase instance = OprecDatabase._(null, null);

  factory OprecDatabase.forTesting(
    DatabaseFactory factory, {
    String path = inMemoryDatabasePath,
  }) => OprecDatabase._(factory, path);

  static const fileName = 'ukm_hub_cache.db';
  static const _version = 1;

  final DatabaseFactory? _factory;
  final String? _path;
  Future<Database>? _opening;

  Future<Database> get database => _opening ??= _open();

  Future<Database> _open() async {
    final path =
        _path ??
        p.join((await getApplicationDocumentsDirectory()).path, fileName);
    return (_factory ?? databaseFactory).openDatabase(
      path,
      options: OpenDatabaseOptions(version: _version, onCreate: _create),
    );
  }

  Future<void> _create(Database db, int version) async {
    await db.execute('''
      CREATE TABLE oprec_posts (
        id             TEXT PRIMARY KEY,
        ukm_name       TEXT NOT NULL,
        title          TEXT NOT NULL,
        description    TEXT NOT NULL,
        close_at       INTEGER NOT NULL,
        logo_url       TEXT,
        poster_url     TEXT,
        requirements   TEXT NOT NULL,
        required_files TEXT NOT NULL,
        terms          TEXT NOT NULL,
        cached_at      INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE registrations (
        id           TEXT PRIMARY KEY,
        owner_id     TEXT NOT NULL,
        post_id      TEXT NOT NULL,
        full_name    TEXT NOT NULL,
        nim          TEXT NOT NULL,
        prodi        TEXT NOT NULL,
        whatsapp     TEXT NOT NULL,
        motivation   TEXT NOT NULL,
        status       TEXT NOT NULL,
        can_modify   INTEGER NOT NULL,
        submitted_at INTEGER NOT NULL,
        updated_at   INTEGER NOT NULL,
        cancelled_at INTEGER,
        files        TEXT NOT NULL,
        history      TEXT NOT NULL,
        post         TEXT,
        cached_at    INTEGER NOT NULL
      )''');
    await db.execute(
      'CREATE INDEX ix_registrations_owner '
      'ON registrations (owner_id, submitted_at)',
    );
  }


  static (String?, List<Object?>) _statusWhere(
    OprecListStatus? status,
    DateTime now,
  ) {
    final nowMs = now.toUtc().millisecondsSinceEpoch;
    return switch (status) {
      null => (null, const []),
      OprecListStatus.open => ('close_at >= ?', [nowMs]),
      OprecListStatus.closed => ('close_at < ?', [nowMs]),
    };
  }

  Future<void> replacePosts(
    List<OprecPost> posts, {
    OprecListStatus? status,
    required DateTime now,
  }) async {
    final db = await database;
    final (where, args) = _statusWhere(status, now);
    final cachedAt = now.toUtc().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.delete('oprec_posts', where: where, whereArgs: args);
      final batch = txn.batch();
      for (final post in posts) {
        batch.insert('oprec_posts', {
          ...post.toMap(),
          'cached_at': cachedAt,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> upsertPost(OprecPost post, {required DateTime now}) async {
    final db = await database;
    await db.insert('oprec_posts', {
      ...post.toMap(),
      'cached_at': now.toUtc().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Cached<List<OprecPost>>?> getPosts({
    OprecListStatus? status,
    required DateTime now,
  }) async {
    final db = await database;
    final (where, args) = _statusWhere(status, now);
    final rows = await db.query(
      'oprec_posts',
      where: where,
      whereArgs: args,
      orderBy: 'close_at ASC',
    );
    if (rows.isEmpty) return null;
    return (
      data: rows.map(OprecPost.fromMap).toList(),
      cachedAt: _oldest(rows),
    );
  }

  Future<Cached<OprecPost>?> getPost(String id) async {
    final db = await database;
    final rows = await db.query(
      'oprec_posts',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    return (data: OprecPost.fromMap(rows.single), cachedAt: _oldest(rows));
  }


  Future<void> replaceRegistrations(
    String ownerId,
    List<Registration> registrations, {
    required DateTime now,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final existing = {
        for (final row in await txn.query(
          'registrations',
          where: 'owner_id = ?',
          whereArgs: [ownerId],
        ))
          row['id']! as String: row,
      };
      await txn.delete(
        'registrations',
        where: 'owner_id = ?',
        whereArgs: [ownerId],
      );
      final batch = txn.batch();
      for (final registration in registrations) {
        batch.insert(
          'registrations',
          _registrationRow(
            ownerId,
            registration,
            existing[registration.id],
            now,
          ),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> upsertRegistration(
    String ownerId,
    Registration registration, {
    required DateTime now,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final old = await txn.query(
        'registrations',
        where: 'id = ? AND owner_id = ?',
        whereArgs: [registration.id, ownerId],
      );
      await txn.insert(
        'registrations',
        _registrationRow(
          ownerId,
          registration,
          old.isEmpty ? null : old.single,
          now,
        ),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  static Map<String, Object?> _registrationRow(
    String ownerId,
    Registration registration,
    Map<String, Object?>? old,
    DateTime now,
  ) {
    final row = registration.toMap();
    if (old != null) {
      if (registration.history.isEmpty) row['history'] = old['history'];
      if (registration.post == null) row['post'] = old['post'];
    }
    return {
      ...row,
      'owner_id': ownerId,
      'cached_at': now.toUtc().millisecondsSinceEpoch,
    };
  }

  Future<Cached<List<Registration>>?> getRegistrations(String ownerId) async {
    final db = await database;
    final rows = await db.query(
      'registrations',
      where: 'owner_id = ?',
      whereArgs: [ownerId],
      orderBy: 'submitted_at DESC',
    );
    if (rows.isEmpty) return null;
    return (
      data: rows.map(Registration.fromMap).toList(),
      cachedAt: _oldest(rows),
    );
  }

  Future<Cached<Registration>?> getRegistration(
    String ownerId,
    String id,
  ) async {
    final db = await database;
    final rows = await db.query(
      'registrations',
      where: 'id = ? AND owner_id = ?',
      whereArgs: [id, ownerId],
    );
    if (rows.isEmpty) return null;
    return (data: Registration.fromMap(rows.single), cachedAt: _oldest(rows));
  }

  Future<void> clear() async {
    final db = await database;
    await db.delete('oprec_posts');
    await db.delete('registrations');
  }

  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    if (opening != null) await (await opening).close();
  }

  static DateTime _oldest(List<Map<String, Object?>> rows) =>
      DateTime.fromMillisecondsSinceEpoch(
        rows.map((r) => r['cached_at']! as int).reduce((a, b) => a < b ? a : b),
        isUtc: true,
      ).toLocal();
}
