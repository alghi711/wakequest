import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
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
      home: AlarmListPage(
        repository: alarmRepository,
        permissionRepository: permissionRepository,
      ),
    );
  }
}
