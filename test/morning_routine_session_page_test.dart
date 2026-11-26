import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/routine_stats/presentation/morning_routine_session_page.dart';

void main() {
  testWidgets(
      'MorningRoutineSessionPage updates daily progress circle on check-off, mark-all, and finishes cleanly',
      (tester) async {
    MorningRoutineSessionSummary? summary;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MorningRoutineSessionPage(
          alarmLabel: 'Bangun Pagi',
          onFinished: (s) => summary = s,
        ),
      ),
    );

    expect(find.text('40%'), findsOneWidget);
    expect(find.text('2 / 5 Aktivitas Selesai'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('session-check-3')));
    await tester.pumpAndSettle();
    expect(find.text('60%'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('mark-all-routine-done-btn')));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Semua Aktivitas Tuntas!'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('finish-routine-session-btn')));
    await tester.pumpAndSettle();

    expect(summary, isNotNull);
    expect(summary!.completedCount, 5);
    expect(summary!.completionPercent, 100);
  });
}
