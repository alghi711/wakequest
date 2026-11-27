import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/models/qr_photo_targets.dart';

/// Offline SQLite CRUD service for per-alarm Photo Challenge object targets
/// (`photo_targets`) plus local ML label synonym lookup.
class PhotoTargetService {
  PhotoTargetService({
    required this.database,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? DateTime.now;

  final WakeQuestDatabase database;
  final DateTime Function() _nowProvider;

  static const Map<String, Set<String>> offlineLabelSynonyms = {
    'cup': {'cup', 'mug', 'coffee cup', 'glass', 'drinkware', 'teacup', 'gelas', 'cangkir'},
    'toothbrush': {'toothbrush', 'dental', 'brush', 'sikat gigi'},
    'bottle': {'bottle', 'water bottle', 'flask', 'tumbler', 'botol'},
    'laptop': {'laptop', 'computer', 'notebook computer', 'keyboard', 'monitor'},
    'book': {'book', 'notebook', 'publication', 'textbook', 'buku'},
    'shoe': {'shoe', 'sneaker', 'footwear', 'running shoe', 'sepatu'},
    'plant': {'plant', 'houseplant', 'flowerpot', 'potted plant', 'leaf', 'tanaman'},
  };

  static Set<String> synonymsFor(String targetLabel) {
    final norm = targetLabel.trim().toLowerCase();
    return offlineLabelSynonyms[norm] ?? {norm};
  }

  static bool isSupportedOfflineLabel(String label) {
    final norm = label.trim().toLowerCase();
    return offlineLabelSynonyms.containsKey(norm);
  }

  Future<PhotoTargetRecord> saveTargetForAlarm({
    required int alarmId,
    required String targetLabel,
    String displayName = '',
    double confidenceThreshold = 0.65,
    String modelKey = 'mlkit_default',
    ChallengeType fallbackChallengeType = ChallengeType.math,
  }) async {
    final cleanLabel = targetLabel.trim().toLowerCase();
    if (cleanLabel.isEmpty) {
      throw ArgumentError('Target objek foto tidak boleh kosong.');
    }
    final clampedThreshold = confidenceThreshold.clamp(0.45, 0.95);
    final cleanDisplay =
        displayName.trim().isEmpty ? cleanLabel : displayName.trim();
    final cleanModel =
        modelKey.trim().isEmpty ? 'mlkit_default' : modelKey.trim();
    final now = _nowProvider();
    final db = await database.open();

    late int id;
    await db.transaction((txn) async {
      await txn.delete(
        DbTables.photoTargets,
        where: 'alarm_id = ?',
        whereArgs: [alarmId],
      );
      id = await txn.insert(DbTables.photoTargets, {
        'alarm_id': alarmId,
        'target_label': cleanLabel,
        'display_name': cleanDisplay,
        'confidence_threshold': clampedThreshold,
        'model_key': cleanModel,
        'fallback_challenge_code': fallbackChallengeType.code,
        'is_active': 1,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });

    return PhotoTargetRecord(
      id: id,
      alarmId: alarmId,
      targetLabel: cleanLabel,
      displayName: cleanDisplay,
      confidenceThreshold: clampedThreshold,
      modelKey: cleanModel,
      fallbackChallengeType: fallbackChallengeType,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<PhotoTargetRecord?> fetchTargetForAlarm(int alarmId) async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.photoTargets,
      where: 'alarm_id = ? AND is_active = 1',
      whereArgs: [alarmId],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PhotoTargetRecord.fromDbMap(rows.first);
  }

  Future<List<PhotoTargetRecord>> fetchAllActiveTargets() async {
    final db = await database.open();
    final rows = await db.query(
      DbTables.photoTargets,
      where: 'is_active = 1',
      orderBy: 'updated_at DESC, id DESC',
    );
    return rows.map(PhotoTargetRecord.fromDbMap).toList(growable: false);
  }

  Future<PhotoTargetRecord?> updateConfidenceThreshold({
    required int alarmId,
    required double threshold,
  }) async {
    final existing = await fetchTargetForAlarm(alarmId);
    if (existing == null) return null;

    final clamped = threshold.clamp(0.45, 0.95);
    final now = _nowProvider();
    final db = await database.open();
    await db.update(
      DbTables.photoTargets,
      {
        'confidence_threshold': clamped,
        'updated_at': now.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [existing.id],
    );
    return fetchTargetForAlarm(alarmId);
  }

  Future<bool> removeTargetForAlarm(int alarmId) async {
    final db = await database.open();
    final deleted = await db.delete(
      DbTables.photoTargets,
      where: 'alarm_id = ?',
      whereArgs: [alarmId],
    );
    return deleted > 0;
  }
}
