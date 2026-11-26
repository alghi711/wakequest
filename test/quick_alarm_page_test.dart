import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/features/alarms/presentation/quick_alarm_page.dart';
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

    final preset15 = find.byKey(const Key('quick-preset-15'));
    await tester.ensureVisible(preset15);
    await tester.tap(preset15);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('quick-alarm-duration-display')))
          .data,
      '15 menit',
    );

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

  testWidgets(
      'Computes midnight rollover ring time and validates zero duration',
      (WidgetTester tester) async {
    final repo = MockAlarmRepository(initialAlarms: const []);
    final lateNight = DateTime(2026, 11, 26, 23, 45);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: QuickAlarmPage(
          repository: repo,
          initialNow: lateNight,
        ),
      ),
    );

    // Default 30 min from 23:45 => Besok, 00:15
    expect(find.text('23:45 → Besok, 00:15'), findsOneWidget);

    // Add 1 hour via stepper -> 1 jam 30 menit => Besok, 01:15
    final hourInc = find.byKey(const Key('quick-hour-inc'));
    await tester.ensureVisible(hourInc);
    await tester.tap(hourInc);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('quick-alarm-duration-display')))
          .data,
      '1 jam 30 menit',
    );
    expect(find.text('23:45 → Besok, 01:15'), findsOneWidget);

    // Reduce to 0 minutes -> error shown & start disabled
    final preset5 = find.byKey(const Key('quick-preset-5'));
    await tester.ensureVisible(preset5);
    await tester.tap(preset5);
    await tester.pumpAndSettle();

    final minus5 = find.byKey(const Key('quick-nudge-minus5'));
    await tester.ensureVisible(minus5);
    await tester.tap(minus5);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('quick-alarm-duration-error')), findsOneWidget);
    final startBtn = tester.widget<FilledButton>(
      find.byKey(const Key('quick-alarm-start-button')),
    );
    expect(startBtn.onPressed, isNull);
  });

  testWidgets('Selecting a preset card uses its scenario label when label is blank',
      (WidgetTester tester) async {
    final repo = MockAlarmRepository(initialAlarms: const []);
    final now = DateTime(2026, 11, 26, 14, 0);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: QuickAlarmPage(repository: repo, initialNow: now),
      ),
    );

    final preset20 = find.byKey(const Key('quick-preset-20'));
    await tester.ensureVisible(preset20);
    await tester.tap(preset20);
    await tester.pumpAndSettle();

    expect(find.text('14:00 → Hari ini, 14:20'), findsOneWidget);

    await tester.tap(find.byKey(const Key('quick-alarm-start-button')));
    await tester.pumpAndSettle();

    expect(repo.alarms.length, 1);
    expect(repo.alarms.first.label, 'Power Nap (20 menit)');
    expect(repo.alarms.first.formattedTime, '14:20');
  });

  testWidgets(
      'Displays segmented countdown preview, estimate note, and cancels running quick alarm',
      (WidgetTester tester) async {
    final repo = MockAlarmRepository();
    final now = DateTime(2026, 11, 26, 10, 0, 0);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: QuickAlarmPage(repository: repo, initialNow: now),
      ),
    );

    expect(find.byKey(const Key('quick-countdown-preview')), findsOneWidget);
    expect(
      find.textContaining('Perkiraan berbunyi Hari ini pukul 10:30'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('existing-quick-countdown-3')), findsOneWidget);

    final deleteQuick = find.byKey(const Key('delete-quick-3'));
    await tester.ensureVisible(deleteQuick);
    await tester.tap(deleteQuick);
    await tester.pumpAndSettle();

    // Confirmation dialog shows current active status
    expect(find.text('Batalkan alarm cepat?'), findsOneWidget);
    expect(find.byKey(const Key('quick-cancel-status-text')), findsOneWidget);

    // Dismiss dialog keeps alarm
    await tester.tap(find.byKey(const Key('quick-cancel-dismiss')));
    await tester.pumpAndSettle();
    expect(repo.getById(3), isNotNull);

    // Confirm cancellation removes alarm and supports undo
    await tester.tap(deleteQuick);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick-cancel-confirm')));
    await tester.pumpAndSettle();

    expect(repo.getById(3), isNull);
    expect(find.byKey(const Key('existing-quick-3')), findsNothing);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(repo.getById(3), isNotNull);
  });
}
