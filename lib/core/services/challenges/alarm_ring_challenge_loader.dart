import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/challenge_combination_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_settings_service.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/ringing/models/alarm_ring_session.dart';

class LoadedRingChallengeBundle {
  const LoadedRingChallengeBundle({
    required this.alarm,
    required this.ringSession,
    required this.challengeSession,
    required this.challenges,
    required this.runtimeSettings,
    required this.warnings,
    required this.alarmFoundInDatabase,
  });

  final Alarm alarm;
  final AlarmRingSession ringSession;
  final ChallengeRunSession challengeSession;
  final List<AlarmChallengeConfig> challenges;
  final AlarmRuntimeSettings? runtimeSettings;
  final List<String> warnings;
  final bool alarmFoundInDatabase;

  bool get hasChallenges => challenges.isNotEmpty;
}

/// Loads and validates an alarm's ordered challenge combination from SQLite
/// at the exact moment the alarm rings, guaranteeing safe fallbacks if a
/// target is missing or the alarm row was deleted.
class AlarmRingChallengeLoader {
  AlarmRingChallengeLoader({
    required this.database,
    required this.alarmRepository,
    AlarmSettingsService? settingsService,
    SqliteChallengeCombinationRepository? combinationRepository,
    DateTime Function()? nowProvider,
  })  : _settingsService = settingsService ??
            AlarmSettingsService(
              database: database,
              alarmRepository: alarmRepository,
            ),
        _combinationRepository = combinationRepository ??
            SqliteChallengeCombinationRepository(database: database),
        _nowProvider = nowProvider ?? DateTime.now;

  final WakeQuestDatabase database;
  final SqliteAlarmRepository alarmRepository;
  final AlarmSettingsService _settingsService;
  final SqliteChallengeCombinationRepository _combinationRepository;
  final DateTime Function() _nowProvider;

  Future<LoadedRingChallengeBundle> loadForRingingAlarm(
    int alarmId, {
    String fallbackLabel = 'WakeQuest Alarm',
  }) async {
    final now = _nowProvider();
    final runtime = await _settingsService.loadAlarmRuntimeSettings(alarmId);

    if (runtime == null) {
      final fallbackAlarm = Alarm(
        id: alarmId,
        label: fallbackLabel,
        hour: now.hour,
        minute: now.minute,
        challenges: const <AlarmChallengeConfig>[],
        createdAt: now,
        updatedAt: now,
      );
      return LoadedRingChallengeBundle(
        alarm: fallbackAlarm,
        ringSession: AlarmRingSession.fromAlarm(fallbackAlarm, now: now),
        challengeSession: ChallengeRunSession.fromAlarm(fallbackAlarm),
        challenges: const <AlarmChallengeConfig>[],
        runtimeSettings: null,
        warnings: const <String>[
          'Data alarm tidak ditemukan di database lokal; membuka mode hentikan langsung yang aman.',
        ],
        alarmFoundInDatabase: false,
      );
    }

    final combination =
        await _combinationRepository.fetchCombinationForAlarm(alarmId);
    final warnings = <String>[...runtime.warnings];
    final validated = await _sanitizeChallengesForRing(
      alarmId: alarmId,
      items: combination.items,
      warnings: warnings,
    );

    final hydratedAlarm = runtime.alarm.copyWith(
      volumeStart: runtime.effectiveVolumeStart,
      volumeMax: runtime.effectiveVolumeMax,
      soundSource: runtime.effectiveSoundSource,
      soundUri: runtime.effectiveSoundUri,
      vibrationPattern: runtime.effectiveVibrationPattern,
      challenges: validated,
    );

    return LoadedRingChallengeBundle(
      alarm: hydratedAlarm,
      ringSession: AlarmRingSession.fromAlarm(hydratedAlarm, now: now),
      challengeSession: ChallengeRunSession.fromAlarm(hydratedAlarm),
      challenges: List<AlarmChallengeConfig>.unmodifiable(validated),
      runtimeSettings: runtime,
      warnings: List<String>.unmodifiable(warnings),
      alarmFoundInDatabase: true,
    );
  }

  Future<List<AlarmChallengeConfig>> _sanitizeChallengesForRing({
    required int alarmId,
    required List<AlarmChallengeConfig> items,
    required List<String> warnings,
  }) async {
    if (items.isEmpty) return const <AlarmChallengeConfig>[];
    final db = await database.open();

    final sorted = List<AlarmChallengeConfig>.from(items)
      ..sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));

    final ready = <AlarmChallengeConfig>[];
    for (final item in sorted) {
      if (item.type == ChallengeType.qr) {
        final qrRows = await db.query(
          DbTables.qrTargets,
          columns: ['id', 'qr_value', 'label'],
          where: 'alarm_id = ?',
          whereArgs: [alarmId],
          limit: 1,
        );
        if (qrRows.isEmpty) {
          warnings.add(
            'QR Target belum terdaftar untuk alarm ini; diganti sementara ke Math Mudah agar tetap dapat diselesaikan.',
          );
          ready.add(
            item.copyWith(
              type: ChallengeType.math,
              difficulty: ChallengeDifficulty.easy,
              config: const {'fallbackFrom': 'QR'},
            ),
          );
          continue;
        }
        ready.add(
          item.copyWith(
            config: <String, dynamic>{
              ...item.config,
              'qrValue': qrRows.first['qr_value'],
              'qrLabel': qrRows.first['label'],
            },
          ),
        );
        continue;
      }

      if (item.type == ChallengeType.photo) {
        final photoRows = await db.query(
          DbTables.photoTargets,
          columns: ['id', 'target_label', 'confidence_threshold', 'model_key'],
          where: 'alarm_id = ?',
          whereArgs: [alarmId],
          limit: 1,
        );
        if (photoRows.isEmpty) {
          warnings.add(
            'Target Foto belum terdaftar untuk alarm ini; diganti sementara ke Typing Mudah agar tetap dapat diselesaikan.',
          );
          ready.add(
            item.copyWith(
              type: ChallengeType.typing,
              difficulty: ChallengeDifficulty.easy,
              config: const {'fallbackFrom': 'PHOTO'},
            ),
          );
          continue;
        }
        ready.add(
          item.copyWith(
            config: <String, dynamic>{
              ...item.config,
              'targetLabel': photoRows.first['target_label'],
              'confidenceThreshold': photoRows.first['confidence_threshold'],
              'modelKey': photoRows.first['model_key'],
            },
          ),
        );
        continue;
      }

      ready.add(item);
    }

    return ready;
  }
}
