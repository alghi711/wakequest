import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/core/repositories/sqlite_alarm_repository.dart';
import 'package:wakequest/core/services/alarm_reschedule_service.dart';
import 'package:wakequest/core/services/exact_alarm_permission_service.dart';
import 'package:wakequest/core/services/native_alarm_scheduler.dart';
import 'package:wakequest/features/alarms/presentation/alarm_form_page.dart';
import 'package:wakequest/features/alarms/presentation/alarm_list_page.dart';
import 'package:wakequest/features/alarms/presentation/quick_alarm_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb) {
    runApp(
      WakeQuestApp(
        alarmRepository: MockAlarmRepository(),
        permissionRepository: MockPermissionRepository(),
      ),
    );
    return;
  }

  final database = WakeQuestDatabase();
  const scheduler = NativeAlarmScheduler();
  final alarmRepository = SqliteAlarmRepository(
    database: database,
    scheduler: scheduler,
  );
  await alarmRepository.initialize();

  final rescheduleService = AlarmRescheduleService(
    repository: alarmRepository,
    scheduler: scheduler,
  );
  await rescheduleService.rescheduleAllActive();

  final permissionRepository = NativePermissionRepository(
    service: const ExactAlarmPermissionService(),
  );
  await permissionRepository.refresh();

  runApp(
    WakeQuestApp(
      alarmRepository: alarmRepository,
      permissionRepository: permissionRepository,
    ),
  );
}

class WakeQuestApp extends StatelessWidget {
  const WakeQuestApp({
    super.key,
    required this.alarmRepository,
    this.permissionRepository,
  });

  final AlarmRepository alarmRepository;
  final PermissionRepository? permissionRepository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WakeQuest — Smart Alarm',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: _WakeQuestHome(
        alarmRepository: alarmRepository,
        permissionRepository: permissionRepository,
      ),
    );
  }
}

class _WakeQuestHome extends StatelessWidget {
  const _WakeQuestHome({
    required this.alarmRepository,
    this.permissionRepository,
  });

  final AlarmRepository alarmRepository;
  final PermissionRepository? permissionRepository;

  Future<void> _openAlarmForm(BuildContext context, {Alarm? existing}) async {
    final result = await Navigator.of(context).push<AlarmFormResult>(
      MaterialPageRoute(
        builder: (_) => AlarmFormPage(
          initialAlarm: existing,
          existingAlarms: alarmRepository.alarms,
        ),
      ),
    );

    if (result == null || !context.mounted) return;

    if (result.action == AlarmFormAction.deleted) {
      final deleted = result.alarm;
      alarmRepository.deleteAlarm(deleted.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Alarm "${deleted.displayLabel}" (${deleted.formattedTime}) dihapus',
            ),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'Urungkan',
              onPressed: () => alarmRepository.restoreAlarm(deleted),
            ),
          ),
        );
      return;
    }

    final savedAlarm = result.alarm;
    if (existing == null) {
      final created = alarmRepository.addAlarm(savedAlarm);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Alarm "${created.displayLabel}" (${created.formattedTime}) dibuat',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      alarmRepository.updateAlarm(savedAlarm);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Alarm "${savedAlarm.displayLabel}" (${savedAlarm.formattedTime}) diperbarui',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openQuickAlarm(BuildContext context) async {
    await Navigator.of(context).push<Alarm>(
      MaterialPageRoute(
        builder: (_) => QuickAlarmPage(repository: alarmRepository),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlarmListPage(
      repository: alarmRepository,
      permissionRepository: permissionRepository,
      onCreateAlarm: () => _openAlarmForm(context),
      onCreateQuickAlarm: () => _openQuickAlarm(context),
      onEditAlarm: (alarm) => _openAlarmForm(context, existing: alarm),
    );
  }
}
