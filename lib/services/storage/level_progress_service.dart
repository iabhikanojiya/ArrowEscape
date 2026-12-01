import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';

/// A level the player started but has not finished yet.
class SavedLevelProgress {
  final List<String> removedPathIds;
  final int lives;

  const SavedLevelProgress({required this.removedPathIds, required this.lives});
}

/// Persists mid-level progress (escaped arrows + lives) per level, so a level
/// resumes where the player left it after leaving the screen or the app
/// being closed/killed.
class LevelProgressService {
  LevelProgressService._();

  // Reads and writes below run synchronously once the prefs instance is in
  // hand (SharedPreferences updates its in-memory copy immediately), so a
  // read-modify-write can't interleave with another one.
  static Map<String, dynamic> _readAll(SharedPreferences prefs) {
    final raw = prefs.getString(AppConstants.storageKeyLevelsInProgress);
    if (raw == null) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{};
  }

  static Future<SavedLevelProgress?> load(int levelNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final all = _readAll(prefs);
      final entry = all['$levelNumber'];
      if (entry is! Map) return null;
      final removed = (entry['removed'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[];
      final lives = (entry['lives'] as num?)?.toInt() ?? 3;
      return SavedLevelProgress(
        removedPathIds: removed,
        lives: lives.clamp(0, 3),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(
    int levelNumber, {
    required List<String> removedPathIds,
    required int lives,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final all = _readAll(prefs);
      // Nothing worth resuming: untouched board with full lives.
      if (removedPathIds.isEmpty && lives >= 3) {
        all.remove('$levelNumber');
      } else {
        all['$levelNumber'] = {'removed': removedPathIds, 'lives': lives};
      }
      await prefs.setString(
        AppConstants.storageKeyLevelsInProgress,
        jsonEncode(all),
      );
    } catch (_) {}
  }

  static Future<void> clear(int levelNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final all = _readAll(prefs);
      if (all.remove('$levelNumber') == null) return;
      await prefs.setString(
        AppConstants.storageKeyLevelsInProgress,
        jsonEncode(all),
      );
    } catch (_) {}
  }
}
