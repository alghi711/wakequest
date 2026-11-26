import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/features/alarms/presentation/alarm_form_page.dart';
import 'package:wakequest/features/alarms/presentation/alarm_list_page.dart';

void main() {
  runApp(
    WakeQuestApp(
      alarmRepository: MockAlarmRepository(),
      permissionRepository: MockPermissionRepository(),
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
      theme: AppTheme.darkTheme,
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
    final result = await Navigator.of(context).push<Alarm>(
      MaterialPageRoute(
        builder: (_) => AlarmFormPage(
          initialAlarm: existing,
          existingAlarms: alarmRepository.alarms,
        ),
      ),
    );

    if (result == null || !context.mounted) return;

    if (existing == null) {
      final created = alarmRepository.addAlarm(result);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Alarm "${created.displayLabel}" (${created.formattedTime}) dibuat',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      alarmRepository.updateAlarm(result);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Alarm "${result.displayLabel}" (${result.formattedTime}) diperbarui',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlarmListPage(
      repository: alarmRepository,
      permissionRepository: permissionRepository,
      onCreateAlarm: () => _openAlarmForm(context),
      onEditAlarm: (alarm) => _openAlarmForm(context, existing: alarm),
    );
  }
}
