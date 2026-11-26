import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';
import 'package:wakequest/features/routine_stats/presentation/widgets/snooze_challenge_summary_card.dart';

void main() {
  testWidgets(
      'SnoozeChallengeSummaryCard computes challenge win rate, snooze average, and emergency badge',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SnoozeChallengeSummaryCard(
              entries: WakeUpHistoryEntry.mockSevenDays(),
            ),
          ),
        ),
      ),
    );

    expect(find.text('SNOOZE & KEBERHASILAN TANTANGAN'), findsOneWidget);
    // 6 wins out of 7 = 86%
    expect(find.text('86%'), findsWidgets);
    expect(find.text('6 dari 7 hari'), findsOneWidget);
    // 5 total snoozes across 7 days = 0.7x
    expect(find.text('0.7×'), findsOneWidget);
    expect(find.text('Bebas Snooze: 3 hari'), findsOneWidget);
    expect(find.text('Darurat: 1×'), findsOneWidget);
  });

  testWidgets('SnoozeChallengeSummaryCard handles empty history gracefully',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: SnoozeChallengeSummaryCard(entries: []),
          ),
        ),
      ),
    );

    expect(find.text('0 dari 0 hari'), findsOneWidget);
    expect(find.byKey(const ValueKey('snooze-coaching-tip')), findsOneWidget);
  });
}
