import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/routine_stats/presentation/routine_stats_page.dart';

void main() {
  testWidgets(
      'RoutineStatsPage toggles mock checklist items and switches to Statistics KPI & history tab',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const RoutineStatsPage(),
      ),
    );

    expect(find.text('Rutinitas & Statistik'), findsOneWidget);
    expect(find.text('2 dari 5 Selesai'), findsOneWidget);

    // Check off item 3 (Stretching)
    await tester.tap(find.byKey(const ValueKey('routine-checkbox-3')));
    await tester.pumpAndSettle();
    expect(find.text('3 dari 5 Selesai'), findsOneWidget);

    // Switch to Statistics tab
    await tester.tap(find.byKey(const ValueKey('tab-wake-stats')));
    await tester.pumpAndSettle();

    expect(find.text('Rata-rata Bangun'), findsOneWidget);
    expect(find.text('Sukses Tantangan'), findsOneWidget);
    expect(find.text('Total Snooze'), findsOneWidget);
    expect(find.textContaining('Bangun Kerja'), findsWidgets);
  });
}
