import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/main.dart';

PermissionRepository _grantedPermissions() => MockPermissionRepository(
      initialStates: {
        for (final type in AppPermissionType.values) type: true,
      },
    );

void main() {
  testWidgets('Creates a new alarm through AlarmFormPage',
      (WidgetTester tester) async {
    final repo = MockAlarmRepository(initialAlarms: const []);
    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: repo,
        permissionRepository: _grantedPermissions(),
      ),
    );

    await tester.tap(find.byKey(const Key('add-alarm-fab')));
    await tester.pumpAndSettle();

    expect(find.text('Alarm Baru'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('alarm-form-label-field')),
      'Latihan Lari Pagi',
    );
    await tester.tap(find.byKey(const Key('alarm-form-day-1')));
    await tester.tap(find.byKey(const Key('alarm-form-day-3')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('alarm-form-save-button')));
    await tester.pumpAndSettle();

    expect(repo.alarms.length, 1);
    expect(repo.alarms.first.label, 'Latihan Lari Pagi');
    expect(repo.alarms.first.daysOfWeek, [1, 3]);
    expect(repo.alarms.first.repeatEnabled, isTrue);
  });

  testWidgets('Edits an existing alarm from AlarmListPage',
      (WidgetTester tester) async {
    final repo = MockAlarmRepository();
    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: repo,
        permissionRepository: _grantedPermissions(),
      ),
    );

    await tester.tap(find.byKey(const Key('alarm-card-1')));
    await tester.pumpAndSettle();

    expect(find.text('Ubah Alarm'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('alarm-form-label-field')),
      'Subuh & Meditasi',
    );
    await tester.tap(find.byKey(const Key('alarm-form-save-top')));
    await tester.pumpAndSettle();

    expect(repo.getById(1)?.label, 'Subuh & Meditasi');
  });
}
