import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get db async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'calosnap.db');
    return openDatabase(
      path,
      version: 2,
      onCreate: (db, v) async {
        await db.execute('''
          CREATE TABLE food_entries(
            id TEXT PRIMARY KEY,
            date TEXT NOT NULL,
            time INTEGER NOT NULL,
            meal TEXT NOT NULL,
            name TEXT NOT NULL,
            grams REAL, calories REAL, protein REAL, carbs REAL, fat REAL,
            micros TEXT,
            imagePath TEXT, note TEXT,
            updatedAt INTEGER NOT NULL,
            deleted INTEGER NOT NULL DEFAULT 0
          )''');
        await db.execute('CREATE INDEX idx_food_date ON food_entries(date)');
        await db.execute('''
          CREATE TABLE weights(
            id TEXT PRIMARY KEY,
            date TEXT NOT NULL,
            weightKg REAL NOT NULL,
            updatedAt INTEGER NOT NULL,
            deleted INTEGER NOT NULL DEFAULT 0
          )''');
        await db.execute('CREATE INDEX idx_weight_date ON weights(date)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE food_entries ADD COLUMN micros TEXT');
        }
      },
    );
  }

  // ---------------- Food ----------------

  Future<void> upsertFood(FoodEntry e) async {
    final d = await db;
    await d.insert('food_entries', e.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteFood(FoodEntry e) async {
    e.deleted = true;
    e.updatedAt = DateTime.now().millisecondsSinceEpoch;
    await upsertFood(e);
  }

  Future<List<FoodEntry>> foodsForDay(String date) async {
    final d = await db;
    final rows = await d.query('food_entries',
        where: 'date = ? AND deleted = 0', whereArgs: [date], orderBy: 'time');
    return rows.map(FoodEntry.fromMap).toList();
  }

  Future<List<FoodEntry>> foodsBetween(String from, String to) async {
    final d = await db;
    final rows = await d.query('food_entries',
        where: 'date >= ? AND date <= ? AND deleted = 0',
        whereArgs: [from, to],
        orderBy: 'date, time');
    return rows.map(FoodEntry.fromMap).toList();
  }

  /// Recently used foods (distinct names) for quick re-adding.
  Future<List<FoodEntry>> recentFoods({int limit = 20}) async {
    final d = await db;
    final rows = await d.rawQuery('''
      SELECT * FROM food_entries WHERE deleted = 0 AND time IN (
        SELECT MAX(time) FROM food_entries WHERE deleted = 0 GROUP BY lower(name)
      ) ORDER BY time DESC LIMIT ?''', [limit]);
    return rows.map(FoodEntry.fromMap).toList();
  }

  Future<List<FoodEntry>> allFoodsRaw() async {
    final d = await db;
    return (await d.query('food_entries')).map(FoodEntry.fromMap).toList();
  }

  // ---------------- Weight ----------------

  Future<void> upsertWeight(WeightLog w) async {
    final d = await db;
    await d.insert('weights', w.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteWeight(WeightLog w) async {
    w.deleted = true;
    w.updatedAt = DateTime.now().millisecondsSinceEpoch;
    await upsertWeight(w);
  }

  Future<WeightLog?> weightForDay(String date) async {
    final d = await db;
    final rows = await d.query('weights',
        where: 'date = ? AND deleted = 0', whereArgs: [date], limit: 1);
    return rows.isEmpty ? null : WeightLog.fromMap(rows.first);
  }

  Future<List<WeightLog>> weights({String? from}) async {
    final d = await db;
    final rows = await d.query('weights',
        where: from == null ? 'deleted = 0' : 'deleted = 0 AND date >= ?',
        whereArgs: from == null ? null : [from],
        orderBy: 'date');
    return rows.map(WeightLog.fromMap).toList();
  }

  Future<WeightLog?> latestWeight() async {
    final d = await db;
    final rows = await d.query('weights',
        where: 'deleted = 0', orderBy: 'date DESC', limit: 1);
    return rows.isEmpty ? null : WeightLog.fromMap(rows.first);
  }

  Future<List<WeightLog>> allWeightsRaw() async {
    final d = await db;
    return (await d.query('weights')).map(WeightLog.fromMap).toList();
  }

  /// Merge records from a backup: last write (updatedAt) wins.
  /// Returns number of rows changed.
  Future<int> mergeFoods(List<FoodEntry> incoming) async {
    final d = await db;
    final existing = {for (final e in await allFoodsRaw()) e.id: e};
    var changed = 0;
    final batch = d.batch();
    for (final e in incoming) {
      final cur = existing[e.id];
      if (cur == null || e.updatedAt > cur.updatedAt) {
        e.imagePath = cur?.imagePath; // keep local photo if any
        batch.insert('food_entries', e.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
        changed++;
      }
    }
    await batch.commit(noResult: true);
    return changed;
  }

  Future<int> mergeWeights(List<WeightLog> incoming) async {
    final d = await db;
    final existing = {for (final w in await allWeightsRaw()) w.id: w};
    var changed = 0;
    final batch = d.batch();
    for (final w in incoming) {
      final cur = existing[w.id];
      if (cur == null || w.updatedAt > cur.updatedAt) {
        batch.insert('weights', w.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
        changed++;
      }
    }
    await batch.commit(noResult: true);
    // Ensure only one active weight per date (keep newest).
    final active = await weights();
    final byDate = <String, WeightLog>{};
    for (final w in active) {
      final prev = byDate[w.date];
      if (prev == null) {
        byDate[w.date] = w;
      } else {
        final loser = prev.updatedAt >= w.updatedAt ? w : prev;
        byDate[w.date] = prev.updatedAt >= w.updatedAt ? prev : w;
        loser.deleted = true;
        await upsertWeight(loser);
      }
    }
    return changed;
  }

  Future<void> clearAll() async {
    final d = await db;
    await d.delete('food_entries');
    await d.delete('weights');
  }
}
