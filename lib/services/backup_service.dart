import 'dart:convert';

import '../db.dart';
import '../models.dart';
import '../state.dart';

/// Builds / applies the JSON backup format shared by file export and Drive.
class BackupService {
  static const int formatVersion = 1;

  static Future<Map<String, dynamic>> buildBackup(AppState state) async {
    final db = AppDatabase.instance;
    return {
      'app': 'CaloSnap',
      'version': formatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': state.profile?.toJson(),
      // Include soft-deleted rows so deletions propagate during sync.
      'foods': (await db.allFoodsRaw()).map((e) => e.toJson()).toList(),
      'weights': (await db.allWeightsRaw()).map((e) => e.toMap()).toList(),
    };
  }

  static Future<String> buildBackupJson(AppState state) async =>
      const JsonEncoder.withIndent(' ').convert(await buildBackup(state));

  /// Validates and decodes backup JSON. Throws [FormatException] if invalid.
  static Map<String, dynamic> decode(String json) {
    final data = jsonDecode(json);
    if (data is! Map<String, dynamic> || data['app'] != 'CaloSnap') {
      throw const FormatException('Not a CaloSnap backup');
    }
    return data;
  }

  /// Applies a backup. Returns number of records that changed locally.
  static Future<int> apply(AppState state, Map<String, dynamic> data,
      {bool replace = false}) async {
    final db = AppDatabase.instance;
    if (replace) await db.clearAll();

    final foods = (data['foods'] as List? ?? [])
        .map((e) => FoodEntry.fromMap((e as Map).cast<String, dynamic>()))
        .toList();
    final weights = (data['weights'] as List? ?? [])
        .map((e) => WeightLog.fromMap((e as Map).cast<String, dynamic>()))
        .toList();

    var changed = await db.mergeFoods(foods);
    changed += await db.mergeWeights(weights);

    final p = data['profile'];
    if (p is Map) {
      final incoming = UserProfile.fromJson(p.cast<String, dynamic>());
      final cur = state.profile;
      if (replace || cur == null || incoming.updatedAt > cur.updatedAt) {
        await state.saveProfile(incoming, touch: false);
        changed++;
      }
    }
    await state.dataChanged();
    return changed;
  }
}
