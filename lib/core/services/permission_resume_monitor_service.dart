import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';
import 'package:wakequest/core/database/database_schema.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/permission_guide_state.dart';
import 'package:wakequest/core/services/android_permission_platform_service.dart';
import 'package:wakequest/core/services/exact_alarm_permission_service.dart';
import 'package:wakequest/core/services/preferences_service.dart';

/// Describes permission state transitions detected between two checks
/// (typically before and after returning from Android Settings on resume).
class PermissionChangeDiff {
  const PermissionChangeDiff({
    required this.previous,
    required this.current,
    required this.newlyGranted,
    required this.newlyRevoked,
    required this.checkedAt,
  });

  final AndroidPermissionStatusSnapshot? previous;
  final AndroidPermissionStatusSnapshot current;
  final List<String> newlyGranted;
  final List<String> newlyRevoked;
  final DateTime checkedAt;

  bool get hasChanges => newlyGranted.isNotEmpty || newlyRevoked.isNotEmpty;

  bool get exactAlarmNewlyGranted =>
      newlyGranted.contains(PermissionGuideStateRecord.exactAlarm);

  bool get criticalRevoked => newlyRevoked.any(
        (key) =>
            key == PermissionGuideStateRecord.notifications ||
            key == PermissionGuideStateRecord.exactAlarm ||
            key == PermissionGuideStateRecord.fullScreenIntent,
      );
}

/// Observes [AppLifecycleState.resumed] to re-check all Android permissions,
/// diff granted/revoked transitions, persist audit records in SQLite
/// `permission_guide_states`, refresh [NativePermissionRepository], and
/// trigger exact-alarm rescheduling when Exact Alarm becomes newly granted.
class PermissionResumeMonitorService extends ChangeNotifier
    with WidgetsBindingObserver {
  PermissionResumeMonitorService({
    required this.platformService,
    this.database,
    this.preferencesService,
    this.nativePermissionRepository,
    this.onExactAlarmNewlyGranted,
    this.onPermissionDiff,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AndroidPermissionPlatformService platformService;
  final WakeQuestDatabase? database;
  final PreferencesService? preferencesService;
  final NativePermissionRepository? nativePermissionRepository;
  final Future<void> Function()? onExactAlarmNewlyGranted;
  final ValueChanged<PermissionChangeDiff>? onPermissionDiff;
  final DateTime Function() _clock;

  AndroidPermissionStatusSnapshot? _lastSnapshot;
  PermissionChangeDiff? _lastDiff;
  bool _observing = false;
  bool _checking = false;

  AndroidPermissionStatusSnapshot? get lastSnapshot => _lastSnapshot;
  PermissionChangeDiff? get lastDiff => _lastDiff;
  bool get isObserving => _observing;

  void startObserving() {
    if (_observing) return;
    WidgetsBinding.instance.addObserver(this);
    _observing = true;
  }

  void stopObserving() {
    if (!_observing) return;
    WidgetsBinding.instance.removeObserver(this);
    _observing = false;
  }

  @override
  void dispose() {
    stopObserving();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(checkNow());
    }
  }

  /// Performs an immediate permission audit, persists state transitions to
  /// SQLite `permission_guide_states`, and emits [PermissionChangeDiff].
  Future<PermissionChangeDiff> checkNow() async {
    if (_checking && _lastDiff != null) {
      return _lastDiff!;
    }
    _checking = true;
    try {
      final now = _clock();
      final next = await platformService.checkDetailedPermissions();
      final prev = _lastSnapshot;

      final newlyGranted = <String>[];
      final newlyRevoked = <String>[];

      if (prev != null) {
        final pairs = <(String key, bool before, bool after)>[
          (
            PermissionGuideStateRecord.notifications,
            prev.notifications,
            next.notifications,
          ),
          (
            PermissionGuideStateRecord.exactAlarm,
            prev.exactAlarm,
            next.exactAlarm,
          ),
          (
            PermissionGuideStateRecord.fullScreenIntent,
            prev.fullScreenIntent,
            next.fullScreenIntent,
          ),
          (
            PermissionGuideStateRecord.batteryOptimization,
            prev.batteryOptimization,
            next.batteryOptimization,
          ),
          (
            PermissionGuideStateRecord.camera,
            prev.camera,
            next.camera,
          ),
          (
            PermissionGuideStateRecord.audioStorage,
            prev.audioStorage,
            next.audioStorage,
          ),
        ];

        for (final entry in pairs) {
          if (!entry.$2 && entry.$3) {
            newlyGranted.add(entry.$1);
          } else if (entry.$2 && !entry.$3) {
            newlyRevoked.add(entry.$1);
          }
        }
      }

      final diff = PermissionChangeDiff(
        previous: prev,
        current: next,
        newlyGranted: List<String>.unmodifiable(newlyGranted),
        newlyRevoked: List<String>.unmodifiable(newlyRevoked),
        checkedAt: now,
      );

      _lastSnapshot = next;
      _lastDiff = diff;

      await _persistStates(next, now);
      if (preferencesService != null) {
        await preferencesService!.recordPermissionAudit();
      }
      if (nativePermissionRepository != null) {
        await nativePermissionRepository!.refresh();
      }
      if (diff.exactAlarmNewlyGranted && onExactAlarmNewlyGranted != null) {
        await onExactAlarmNewlyGranted!();
      }

      onPermissionDiff?.call(diff);
      notifyListeners();
      return diff;
    } finally {
      _checking = false;
    }
  }

  /// Reads all locally persisted rows from `permission_guide_states`.
  Future<List<PermissionGuideStateRecord>> readPersistedStates() async {
    final activeDb = database;
    if (activeDb == null) return const <PermissionGuideStateRecord>[];
    final db = await activeDb.open();
    final rows = await db.query(
      DbTables.permissionGuideStates,
      orderBy: 'is_critical DESC, permission_key ASC',
    );
    return rows.map(PermissionGuideStateRecord.fromDbMap).toList(growable: false);
  }

  Future<void> _persistStates(
    AndroidPermissionStatusSnapshot snapshot,
    DateTime checkedAt,
  ) async {
    final activeDb = database;
    if (activeDb == null) return;

    final db = await activeDb.open();
    final incoming = snapshot.toStateRecords(checkedAt);

    await db.transaction((txn) async {
      for (final record in incoming) {
        final existingRows = await txn.query(
          DbTables.permissionGuideStates,
          where: 'permission_key = ?',
          whereArgs: [record.permissionKey],
          limit: 1,
        );

        if (existingRows.isEmpty) {
          await txn.insert(
            DbTables.permissionGuideStates,
            record.toDbMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          continue;
        }

        final existing = PermissionGuideStateRecord.fromDbMap(existingRows.first);
        final merged = existing.copyWith(
          isGranted: record.isGranted,
          isCritical: record.isCritical,
          lastCheckedAt: checkedAt,
          lastGrantedAt:
              record.isGranted ? checkedAt : existing.lastGrantedAt,
          lastDeniedAt:
              record.isGranted ? existing.lastDeniedAt : checkedAt,
          updatedAt: checkedAt,
        );

        await txn.update(
          DbTables.permissionGuideStates,
          merged.toDbMap(),
          where: 'permission_key = ?',
          whereArgs: [record.permissionKey],
        );
      }
    });
  }
}
