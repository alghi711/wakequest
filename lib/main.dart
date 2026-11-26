import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/features/alarms/presentation/alarm_list_page.dart';

void main() {
  runApp(WakeQuestApp(alarmRepository: MockAlarmRepository()));
}

class WakeQuestApp extends StatelessWidget {
  const WakeQuestApp({
    super.key,
    required this.alarmRepository,
  });

  final AlarmRepository alarmRepository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WakeQuest — Smart Alarm',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: AlarmListPage(repository: alarmRepository),
    );
  }
}
