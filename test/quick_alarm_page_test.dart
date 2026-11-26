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
  testWidgets(
      'Opens QuickAlarmPage, displays existing mock quick alarms, and creates new quick alarm',
      (WidgetTester tester) async {
    final repo = MockAlarmRepository();
    final initialCount = repo.alarms.length;

    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: repo,
        permissionRepository: _grantedPermissions(),
      ),
    );

    await tester.tap(find.byKey(const Key('quick-alarm-button')));
    await tester.pumpAndSettle();

    expect(find.text('Alarm Cepat'), findsOneWidget);
    expect(find.byKey(const Key('existing-quick-3')), findsOneWidget);

    await tester.tap(find.byKey(const Key('quick-preset-15')));
    await tester.pumpAndSettle();
    expect(find.text('15 menit'), findsWidgets);

    final labelField = find.byKey(const Key('quick-alarm-label-field'));
    await tester.ensureVisible(labelField);
    await tester.enterText(labelField, 'Power Nap');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('quick-alarm-start-button')));
    await tester.pumpAndSettle();

    expect(repo.alarms.length, initialCount + 1);
    final created = repo.alarms.firstWhere((a) => a.label == 'Power Nap');
    expect(created.quickAlarm, isTrue);
    expect(created.enabled, isTrue);
    expect(created.repeatEnabled, isFalse);
  });
}
