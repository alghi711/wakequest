import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';

class PermissionAdvisory {
  const PermissionAdvisory({
    required this.type,
    required this.message,
  });

  final AppPermissionType type;
  final String message;
}

class AlarmPermissionSnapshot {
  const AlarmPermissionSnapshot({
    required this.exactAlarm,
    required this.notifications,
    required this.fullScreenIntent,
    required this.batteryOptimization,
  });

  final bool exactAlarm;
  final bool notifications;
  final bool fullScreenIntent;
  final bool batteryOptimization;

  bool get fallbackModeActive => !exactAlarm;

  String get exactAlarmSummary => exactAlarm
      ? 'Izin Exact Alarm aktif — alarm dijadwalkan tepat waktu dengan setExactAndAllowWhileIdle.'
      : 'Izin Exact Alarm belum aktif — WakeQuest memakai fallback perkiraan waktu Android dan tidak mengklaim ketepatan detik.';

  List<PermissionAdvisory> evaluateBeforeScheduling() {
    final advisories = <PermissionAdvisory>[];
    if (!exactAlarm) {
      advisories.add(
        const PermissionAdvisory(
          type: AppPermissionType.exactAlarm,
          message:
              'Izin Exact Alarm belum aktif; jadwal memakai fallback sistem Android dan dapat sedikit bergeser.',
        ),
      );
    }
    if (!notifications) {
      advisories.add(
        const PermissionAdvisory(
          type: AppPermissionType.notifications,
          message:
              'Izin Notifikasi belum aktif; kontrol alarm dan Emergency Stop tidak dapat muncul di panel notifikasi.',
        ),
      );
    }
    if (!fullScreenIntent) {
      advisories.add(
        const PermissionAdvisory(
          type: AppPermissionType.fullScreenIntent,
          message:
              'Izin Layar Penuh belum aktif; saat layar terkunci alarm hanya muncul sebagai notifikasi biasa.',
        ),
      );
    }
    return List<PermissionAdvisory>.unmodifiable(advisories);
  }
}

class ExactAlarmPermissionService {
  const ExactAlarmPermissionService({MethodChannel? channel})
      : _channel = channel ?? defaultChannel;

  static const MethodChannel defaultChannel = MethodChannel(
    'com.wakequest.wakequest/permissions',
  );

  final MethodChannel _channel;

  Future<AlarmPermissionSnapshot> checkPermissions() async {
    if (kIsWeb) {
      return const AlarmPermissionSnapshot(
        exactAlarm: false,
        notifications: true,
        fullScreenIntent: false,
        batteryOptimization: false,
      );
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'checkPermissions',
      );
      return AlarmPermissionSnapshot(
        exactAlarm: raw?['exactAlarm'] as bool? ?? false,
        notifications: raw?['notifications'] as bool? ?? false,
        fullScreenIntent: raw?['fullScreenIntent'] as bool? ?? false,
        batteryOptimization: raw?['batteryOptimization'] as bool? ?? false,
      );
    } on MissingPluginException {
      return const AlarmPermissionSnapshot(
        exactAlarm: false,
        notifications: false,
        fullScreenIntent: false,
        batteryOptimization: false,
      );
    } on PlatformException {
      return const AlarmPermissionSnapshot(
        exactAlarm: false,
        notifications: false,
        fullScreenIntent: false,
        batteryOptimization: false,
      );
    }
  }

  Future<bool> isExactAlarmGranted() async {
    final snapshot = await checkPermissions();
    return snapshot.exactAlarm;
  }

  Future<bool> openExactAlarmSettings() =>
      openPermissionSettings(AppPermissionType.exactAlarm);

  Future<bool> requestNotificationPermission() async {
    if (kIsWeb) return true;
    try {
      final granted = await _channel.invokeMethod<bool>(
        'requestNotificationPermission',
      );
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openPermissionSettings(AppPermissionType type) async {
    if (kIsWeb) return false;
    try {
      final opened = await _channel.invokeMethod<bool>(
        'openPermissionSettings',
        <String, Object?>{'type': type.name},
      );
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

class NativePermissionRepository extends PermissionRepository {
  NativePermissionRepository({required this.service});

  final ExactAlarmPermissionService service;
  AlarmPermissionSnapshot _snapshot = const AlarmPermissionSnapshot(
    exactAlarm: false,
    notifications: false,
    fullScreenIntent: false,
    batteryOptimization: false,
  );

  AlarmPermissionSnapshot get snapshot => _snapshot;

  Future<AlarmPermissionSnapshot> refresh() async {
    _snapshot = await service.checkPermissions();
    notifyListeners();
    return _snapshot;
  }

  @override
  bool isGranted(AppPermissionType type) {
    switch (type) {
      case AppPermissionType.exactAlarm:
        return _snapshot.exactAlarm;
      case AppPermissionType.notifications:
        return _snapshot.notifications;
      case AppPermissionType.fullScreenIntent:
        return _snapshot.fullScreenIntent;
      case AppPermissionType.batteryOptimization:
        return _snapshot.batteryOptimization;
    }
  }

  @override
  void setPermission(AppPermissionType type, bool granted) {
    if (!granted) return;
    if (type == AppPermissionType.notifications) {
      unawaited(
        service.requestNotificationPermission().then((ok) async {
          if (!ok) {
            await service.openPermissionSettings(type);
          }
          await refresh();
        }),
      );
      return;
    }
    unawaited(service.openPermissionSettings(type).then((_) => refresh()));
  }

  @override
  void grantAll() {
    final firstMissing = missingPermissions.isNotEmpty
        ? missingPermissions.first
        : AppPermissionType.exactAlarm;
    unawaited(
      service.openPermissionSettings(firstMissing).then((_) => refresh()),
    );
  }
}
