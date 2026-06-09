import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/family_preference_profile.dart';
import 'db_helper.dart';

class FamilyPreferenceProfileDao {
  static const table = 'family_preference_profiles';

  final DBHelper _db;

  FamilyPreferenceProfileDao(this._db);

  Future<FamilyPreferenceProfile?> fetchByUid(String uid) async {
    final rows = await _db.queryAll(
      table,
      where: 'uid = ?',
      whereArgs: [uid],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  Future<void> upsert(FamilyPreferenceProfile profile) async {
    final db = await _db.database;
    await db.insert(
      table,
      _toRow(profile),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteByUid(String uid) async {
    final db = await _db.database;
    await db.delete(table, where: 'uid = ?', whereArgs: [uid]);
  }

  Map<String, dynamic> _toRow(FamilyPreferenceProfile profile) => {
    'uid': profile.uid,
    'values_json': jsonEncode(profile.values),
    'focus_areas_json': jsonEncode(profile.focusAreas),
    'pressure_point': profile.pressurePoint,
    'module_scores_json': jsonEncode(profile.moduleScores),
    'starter_suggestion_ids_json': jsonEncode(profile.starterSuggestionIds),
    'created_at': profile.createdAt.toIso8601String(),
    'updated_at': profile.updatedAt.toIso8601String(),
  };

  FamilyPreferenceProfile _fromRow(Map<String, dynamic> row) {
    return FamilyPreferenceProfile(
      uid: row['uid']?.toString() ?? '',
      values: _decodeStringList(row['values_json']),
      focusAreas: _decodeStringList(row['focus_areas_json']),
      pressurePoint: row['pressure_point']?.toString() ?? '',
      moduleScores: _decodeScores(row['module_scores_json']),
      starterSuggestionIds: _decodeStringList(
        row['starter_suggestion_ids_json'],
      ),
      createdAt:
          DateTime.tryParse(row['created_at']?.toString() ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(row['updated_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  List<String> _decodeStringList(Object? raw) {
    try {
      final decoded = jsonDecode(raw?.toString() ?? '[]');
      if (decoded is! List) return const [];
      return decoded.map((item) => item.toString()).toList();
    } catch (_) {
      return const [];
    }
  }

  Map<String, int> _decodeScores(Object? raw) {
    try {
      final decoded = jsonDecode(raw?.toString() ?? '{}');
      if (decoded is! Map) return const {};
      return {
        for (final entry in decoded.entries)
          entry.key.toString():
              entry.value is num
                  ? (entry.value as num).toInt()
                  : int.tryParse('${entry.value}') ?? 0,
      };
    } catch (_) {
      return const {};
    }
  }
}
