import 'package:flutter/foundation.dart';

enum AppPermissionType {
  exactAlarm(
    title: 'Alarm Tepat Waktu (Exact Alarm)',
    shortLabel: 'Exact Alarm',
    impactWhenDenied:
        'Tanpa izin ini, alarm memakai fallback perkiraan waktu Android dan bisa sedikit meleset.',
    isCritical: true,
  ),
  notifications(
    title: 'Notifikasi Alarm',
    shortLabel: 'Notifikasi',
    impactWhenDenied:
        'Notifikasi dan kontrol Emergency Stop tidak dapat muncul saat alarm berbunyi.',
    isCritical: true,
  ),
  fullScreenIntent(
    title: 'Layar Penuh Saat Terkunci',
    shortLabel: 'Full-Screen',
    impactWhenDenied:
        'Saat layar terkunci, alarm hanya muncul di panel notifikasi alih-alih layar penuh.',
    isCritical: true,
  ),
  batteryOptimization(
    title: 'Pengecualian Hemat Baterai',
    shortLabel: 'Baterai',
    impactWhenDenied:
        'Mode Doze atau pembatasan baterai perangkat dapat menunda bunyi alarm di latar belakang.',
    isCritical: false,
  );

  const AppPermissionType({
    required this.title,
    required this.shortLabel,
    required this.impactWhenDenied,
    required this.isCritical,
  });

  final String title;
  final String shortLabel;
  final String impactWhenDenied;
  final bool isCritical;
}

abstract class PermissionRepository extends ChangeNotifier {
  bool isGranted(AppPermissionType type);

  List<AppPermissionType> get missingPermissions => AppPermissionType.values
      .where((type) => !isGranted(type))
      .toList(growable: false);

  List<AppPermissionType> get missingCriticalPermissions =>
      AppPermissionType.values
          .where((type) => type.isCritical && !isGranted(type))
          .toList(growable: false);

  bool get allCriticalGranted => missingCriticalPermissions.isEmpty;

  bool get allGranted => missingPermissions.isEmpty;

  void setPermission(AppPermissionType type, bool granted);

  void grantAll();
}

class MockPermissionRepository extends PermissionRepository {
  MockPermissionRepository({Map<AppPermissionType, bool>? initialStates})
      : _states = {
          AppPermissionType.exactAlarm: false,
          AppPermissionType.notifications: true,
          AppPermissionType.fullScreenIntent: false,
          AppPermissionType.batteryOptimization: false,
          ...?initialStates,
        };

  final Map<AppPermissionType, bool> _states;

  @override
  bool isGranted(AppPermissionType type) => _states[type] ?? false;

  @override
  void setPermission(AppPermissionType type, bool granted) {
    if (_states[type] == granted) return;
    _states[type] = granted;
    notifyListeners();
  }

  @override
  void grantAll() {
    var changed = false;
    for (final type in AppPermissionType.values) {
      if (_states[type] != true) {
        _states[type] = true;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }
}
