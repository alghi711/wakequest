import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/main.dart';

void main() {
  testWidgets('AlarmListPage displays seeded alarms and toggles enabled state',
      (WidgetTester tester) async {
    final repository = MockAlarmRepository();
    await tester.pumpWidget(WakeQuestApp(alarmRepository: repository));

    expect(find.text('WakeQuest'), findsOneWidget);
    expect(find.text('Daftar Alarm'), findsOneWidget);
    expect(find.text('Bangun Pagi & Olahraga'), findsOneWidget);
    expect(find.text('05:30'), findsWidgets);
    expect(find.text('3 aktif dari 4 alarm'), findsOneWidget);

    // Toggle first alarm off
    await tester.tap(find.byKey(const Key('alarm-switch-1')));
    await tester.pumpAndSettle();

    expect(repository.getById(1)?.enabled, isFalse);
    expect(find.text('2 aktif dari 4 alarm'), findsOneWidget);
    expect(find.textContaining('dinonaktifkan'), findsOneWidget);

    // Undo toggle via snackbar action
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();

    expect(repository.getById(1)?.enabled, isTrue);
    expect(find.text('3 aktif dari 4 alarm'), findsOneWidget);
  });

  testWidgets('AlarmListPage filters quick alarms', (WidgetTester tester) async {
    final repository = MockAlarmRepository();
    await tester.pumpWidget(WakeQuestApp(alarmRepository: repository));

    await tester.tap(find.byKey(const Key('filter-quick')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('alarm-card-3')), findsOneWidget);
    expect(find.byKey(const Key('alarm-card-1')), findsNothing);
  });

  testWidgets('AlarmListPage renders empty state when repository has no alarms',
      (WidgetTester tester) async {
    final emptyRepo = MockAlarmRepository(initialAlarms: const []);
    await tester.pumpWidget(WakeQuestApp(alarmRepository: emptyRepo));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada alarm tersimpan'), findsOneWidget);
    expect(find.text('Buat Alarm Pertama'), findsOneWidget);
  });
}
