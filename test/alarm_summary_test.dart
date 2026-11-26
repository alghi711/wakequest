import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/features/alarms/presentation/widgets/alarm_list_summary_strip.dart';
import 'package:wakequest/main.dart';

PermissionRepository _grantedPermissions() => MockPermissionRepository(
      initialStates: {
        for (final type in AppPermissionType.values) type: true,
      },
    );

void main() {
  testWidgets(
      'AlarmListPage renders summary strip and warns about nearby alarms in form',
      (WidgetTester tester) async {
    final now = DateTime.now();
    final repo = MockAlarmRepository(
      initialAlarms: [
        Alarm(
          id: 1,
          label: 'Subuh',
          hour: 5,
          minute: 30,
          daysOfWeek: const [1, 2, 3, 4, 5],
          repeatEnabled: true,
          enabled: true,
          createdAt: now,
          updatedAt: now,
        ),
        Alarm(
          id: 2,
          label: 'Cadangan Subuh',
          hour: 5,
          minute: 35,
          daysOfWeek: const [1, 2, 3, 4, 5],
          repeatEnabled: true,
          enabled: true,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    expect(AlarmListSummaryStrip.hasNearbyActiveAlarms(repo.alarms), isTrue);

    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: repo,
        permissionRepository: _grantedPermissions(),
      ),
    );

    expect(find.byKey(const Key('alarm-list-summary-strip')), findsOneWidget);
    expect(find.byKey(const Key('nearby-alarms-warning')), findsOneWidget);

    // Open form and select 05:30 preset -> triggers nearby notice
    await tester.tap(find.byKey(const Key('add-alarm-fab')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('time-preset-0530')));
    await tester.pumpAndSettle();

    final notice = find.byKey(const Key('form-nearby-alarm-notice'));
    await tester.ensureVisible(notice);
    expect(notice, findsOneWidget);
  });
}
