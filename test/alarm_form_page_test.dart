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

    final labelField = find.byKey(const Key('alarm-form-label-field'));
    await tester.ensureVisible(labelField);
    await tester.enterText(labelField, 'Latihan Lari Pagi');

    final day1 = find.byKey(const Key('alarm-form-day-1'));
    await tester.ensureVisible(day1);
    await tester.tap(day1);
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
    final labelField = find.byKey(const Key('alarm-form-label-field'));
    await tester.ensureVisible(labelField);
    await tester.enterText(labelField, 'Subuh & Meditasi');
    await tester.tap(find.byKey(const Key('alarm-form-save-top')));
    await tester.pumpAndSettle();

    expect(repo.getById(1)?.label, 'Subuh & Meditasi');
  });

  testWidgets('Adjusts time via steppers/presets and selects weekday presets',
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

    // Tap preset 05:30 then increment hour by 1 and decrement minute by 1 => 06:29
    await tester.tap(find.byKey(const Key('time-preset-0530')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('time-hour-inc')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('time-minute-dec')));
    await tester.pumpAndSettle();

    // Scroll to weekday preset and tap Hari Kerja
    final weekdaysChip = find.byKey(const Key('days-preset-weekdays'));
    await tester.ensureVisible(weekdaysChip);
    await tester.tap(weekdaysChip);
    await tester.pumpAndSettle();

    expect(find.text('Jadwal: Hari kerja (Sen–Jum)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('alarm-form-save-button')));
    await tester.pumpAndSettle();

    expect(repo.alarms.length, 1);
    expect(repo.alarms.first.formattedTime, '06:29');
    expect(repo.alarms.first.daysOfWeek, [1, 2, 3, 4, 5]);
    expect(repo.alarms.first.repeatEnabled, isTrue);
  });
}
