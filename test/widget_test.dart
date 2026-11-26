import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/main.dart';

PermissionRepository _allGrantedPermissions() => MockPermissionRepository(
      initialStates: {
        for (final type in AppPermissionType.values) type: true,
      },
    );

void main() {
  testWidgets('AlarmListPage displays seeded alarms and toggles enabled state',
      (WidgetTester tester) async {
    final repository = MockAlarmRepository();
    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: repository,
        permissionRepository: _allGrantedPermissions(),
      ),
    );

    expect(find.text('WakeQuest'), findsOneWidget);
    expect(find.text('Daftar Alarm'), findsOneWidget);
    expect(find.text('3 aktif dari 4 alarm'), findsOneWidget);

    // Scroll to alarm card 1
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -480));
    await tester.pumpAndSettle();

    expect(find.text('Bangun Pagi & Olahraga'), findsOneWidget);
    expect(find.text('05:30'), findsWidgets);

    // Toggle first alarm off
    await tester.tap(find.byKey(const Key('alarm-switch-1')));
    await tester.pumpAndSettle();

    expect(repository.getById(1)?.enabled, isFalse);
    expect(find.textContaining('dinonaktifkan'), findsOneWidget);

    // Undo toggle via snackbar action
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();

    expect(repository.getById(1)?.enabled, isTrue);
  });

  testWidgets('AlarmListPage filters quick alarms', (WidgetTester tester) async {
    final repository = MockAlarmRepository();
    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: repository,
        permissionRepository: _allGrantedPermissions(),
      ),
    );

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -420));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('filter-quick')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('alarm-card-3')), findsOneWidget);
    expect(find.byKey(const Key('alarm-card-1')), findsNothing);
  });

  testWidgets('AlarmListPage renders empty state when repository has no alarms',
      (WidgetTester tester) async {
    final emptyRepo = MockAlarmRepository(initialAlarms: const []);
    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: emptyRepo,
        permissionRepository: _allGrantedPermissions(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -420));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada alarm tersimpan'), findsOneWidget);
    expect(find.text('Buat Alarm Pertama'), findsOneWidget);
  });

  testWidgets('AlarmListPage confirms deletion and supports undo restore',
      (WidgetTester tester) async {
    final repository = MockAlarmRepository();
    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: repository,
        permissionRepository: _allGrantedPermissions(),
      ),
    );

    // Scroll down so alarm card 1 is clearly visible
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -480));
    await tester.pumpAndSettle();

    // Open menu on alarm 1 and cancel deletion
    await tester.tap(find.byKey(const Key('alarm-menu-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus alarm'));
    await tester.pumpAndSettle();

    expect(find.text('Hapus alarm?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cancel-delete-alarm-button')));
    await tester.pumpAndSettle();
    expect(repository.getById(1), isNotNull);

    // Confirm deletion
    await tester.tap(find.byKey(const Key('alarm-menu-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus alarm'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-alarm-button')));
    await tester.pumpAndSettle();

    expect(repository.getById(1), isNull);
    expect(find.byKey(const Key('alarm-card-1')), findsNothing);

    // Undo deletion restores alarm
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();

    expect(repository.getById(1), isNotNull);
    expect(find.byKey(const Key('alarm-card-1')), findsOneWidget);
  });
}
