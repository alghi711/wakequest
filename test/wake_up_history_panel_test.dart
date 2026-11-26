import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';
import 'package:wakequest/features/routine_stats/presentation/widgets/wake_up_history_panel.dart';

void main() {
  testWidgets(
      'WakeUpHistoryPanel renders 7-day trend bars and filters on-time vs emergency entries',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: WakeUpHistoryPanel(
              entries: WakeUpHistoryEntry.mockSevenDays(),
            ),
          ),
        ),
      ),
    );

    expect(find.text('RIWAYAT BANGUN (7)'), findsOneWidget);
    expect(find.byKey(const ValueKey('wake-bar-1')), findsOneWidget);

    // Filter to Emergency Stop only -> shows 1 entry (id 7)
    await tester.tap(find.byKey(const ValueKey('history-filter-emergency')));
    await tester.pumpAndSettle();
    expect(find.text('RIWAYAT BANGUN (1)'), findsOneWidget);
    expect(find.byKey(const ValueKey('wake-history-row-7')), findsOneWidget);
    expect(find.byKey(const ValueKey('wake-history-row-1')), findsNothing);

    // Filter to On-time (0 snoozes, not emergency) -> shows 3 entries (1, 3, 6)
    await tester.tap(find.byKey(const ValueKey('history-filter-onTime')));
    await tester.pumpAndSettle();
    expect(find.text('RIWAYAT BANGUN (3)'), findsOneWidget);

    // Tap emergency summary banner -> switches to emergency view with explicit badge & detail modal
    await tester.tap(
      find.byKey(const ValueKey('history-emergency-summary-banner')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('emergency-marker-badge-7')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('wake-history-row-7')));
    await tester.pumpAndSettle();
    expect(find.text('Catatan Hentikan Darurat'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('close-emergency-detail-btn')));
    await tester.pumpAndSettle();
  });
}
