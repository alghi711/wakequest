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

    await tester.scrollUntilVisible(
      find.byKey(const Key('alarm-card-1')),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const Key('alarm-card-1')));
    await tester.pumpAndSettle();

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

  testWidgets(
      'Blocks saving when weekly repeat is enabled with zero active days',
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

    // Enable repeat switch while no days are selected
    final repeatSwitch = find.byKey(const Key('alarm-form-repeat-switch'));
    await tester.ensureVisible(repeatSwitch);
    await tester.tap(repeatSwitch);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('days-validation-error')), findsOneWidget);

    // Try saving — should stay on form and not save
    await tester.tap(find.byKey(const Key('alarm-form-save-button')));
    await tester.pumpAndSettle();
    expect(repo.alarms, isEmpty);
    expect(find.text('Alarm Baru'), findsOneWidget);

    // Select a day — error clears and save succeeds
    final day2 = find.byKey(const Key('alarm-form-day-2'));
    await tester.ensureVisible(day2);
    await tester.tap(day2);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('days-validation-error')), findsNothing);

    await tester.tap(find.byKey(const Key('alarm-form-save-button')));
    await tester.pumpAndSettle();

    expect(repo.alarms.length, 1);
    expect(repo.alarms.first.daysOfWeek, [2]);
    expect(repo.alarms.first.repeatEnabled, isTrue);
  });

  testWidgets('Selects quick label suggestion and toggles active-after-save',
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

    final suggestion = find.byKey(const Key('label-suggestion-Olahraga'));
    await tester.ensureVisible(suggestion);
    await tester.tap(suggestion);
    await tester.pumpAndSettle();

    final enabledSwitch = find.byKey(const Key('alarm-form-enabled-switch'));
    await tester.ensureVisible(enabledSwitch);
    await tester.tap(enabledSwitch);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('alarm-form-save-button')));
    await tester.pumpAndSettle();

    expect(repo.alarms.length, 1);
    expect(repo.alarms.first.label, 'Olahraga');
    expect(repo.alarms.first.enabled, isFalse);
  });

  testWidgets('Shows live summary card and guards unsaved changes on cancel',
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

    // Summary card is visible when scrolled
    final summaryCard = find.byKey(const Key('alarm-save-summary-card'));
    await tester.ensureVisible(summaryCard);
    expect(summaryCard, findsOneWidget);

    // Edit label so form has unsaved changes
    final labelField = find.byKey(const Key('alarm-form-label-field'));
    await tester.ensureVisible(labelField);
    await tester.enterText(labelField, 'Jangan Simpan');
    await tester.pumpAndSettle();

    // Tap Batal -> triggers discard confirmation dialog
    await tester.tap(find.byKey(const Key('alarm-form-cancel-button')));
    await tester.pumpAndSettle();
    expect(find.text('Buang perubahan?'), findsOneWidget);

    // Keep editing stays on form
    await tester.tap(find.byKey(const Key('discard-dialog-keep-editing')));
    await tester.pumpAndSettle();
    expect(find.text('Alarm Baru'), findsOneWidget);

    // Cancel again and discard -> pops back to AlarmListPage without saving
    await tester.tap(find.byKey(const Key('alarm-form-cancel-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('discard-dialog-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Daftar Alarm'), findsOneWidget);
    expect(repo.alarms, isEmpty);
  });

  testWidgets('Toggles status and deletes alarm from Edit mode with undo',
      (WidgetTester tester) async {
    final repo = MockAlarmRepository();
    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: repo,
        permissionRepository: _grantedPermissions(),
      ),
    );

    await tester.scrollUntilVisible(
      find.byKey(const Key('alarm-card-1')),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const Key('alarm-card-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('alarm-card-1')));
    await tester.pumpAndSettle();

    // Toggle top active switch off and verify text updates
    await tester.tap(find.byKey(const Key('edit-alarm-top-switch')));
    await tester.pumpAndSettle();
    expect(find.text('Alarm Nonaktif'), findsOneWidget);

    // Delete alarm from form
    final deleteBtn = find.byKey(const Key('alarm-form-delete-button'));
    await tester.ensureVisible(deleteBtn);
    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();

    expect(find.text('Hapus alarm ini?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('form-delete-confirm')));
    await tester.pumpAndSettle();

    expect(repo.getById(1), isNull);

    // Undo restores alarm
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(repo.getById(1), isNotNull);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.text('Koleksi Alarmku'), findsOneWidget);
  });

  testWidgets(
      'Configures Gentle Wake, Smart Snooze, Wake-up Check and exposes accessibility labels',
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

    // Check day semantic label for screen readers
    expect(find.bySemanticsLabel('Hari Senin'), findsOneWidget);

    // Configure Gentle Wake off, Snooze 10m x2, Wake-up Check 5m
    final gentleSwitch = find.byKey(const Key('gentle-wake-switch'));
    await tester.ensureVisible(gentleSwitch);
    await tester.tap(gentleSwitch);
    await tester.pumpAndSettle();

    final snoozeMax2 = find.byKey(const Key('snooze-max-2'));
    await tester.ensureVisible(snoozeMax2);
    await tester.tap(snoozeMax2);
    await tester.pumpAndSettle();

    final snooze10 = find.byKey(const Key('snooze-duration-10'));
    await tester.ensureVisible(snooze10);
    await tester.tap(snooze10);
    await tester.pumpAndSettle();

    final wakeup5 = find.byKey(const Key('wakeup-check-5'));
    await tester.ensureVisible(wakeup5);
    await tester.tap(wakeup5);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('alarm-form-save-button')));
    await tester.pumpAndSettle();

    expect(repo.alarms.length, 1);
    final saved = repo.alarms.first;
    expect(saved.gentleWakeEnabled, isFalse);
    expect(saved.snoozeMax, 2);
    expect(saved.snoozeDurationMin, 10);
    expect(saved.wakeupCheckDelayMin, 5);
  });
}
