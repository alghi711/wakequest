import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/presentation/widgets/math_challenge_panel.dart';
import 'package:wakequest/features/ringing/models/alarm_ring_session.dart';
import 'package:wakequest/features/ringing/presentation/alarm_ring_flow_page.dart';
import 'package:wakequest/features/ringing/presentation/alarm_ring_page.dart';
import 'package:wakequest/features/ringing/presentation/widgets/alarm_completion_summary_sheet.dart';

void main() {
  testWidgets(
      'AlarmRingFlowPage completes Ring -> Math Challenge -> Completion Summary',
      (tester) async {
    final fixedNow = DateTime(2026, 11, 26, 5, 30, 0);
    AlarmCompletionSummary? finishedSummary;

    final session = AlarmRingSession.fromAlarm(
      Alarm(
        id: 11,
        label: 'Bangun Pagi',
        hour: 5,
        minute: 30,
        wakeupCheckDelayMin: 5,
        challenges: const [
          AlarmChallengeConfig(
            id: 1,
            type: ChallengeType.math,
            difficulty: ChallengeDifficulty.easy,
            sequenceOrder: 1,
          ),
        ],
        createdAt: fixedNow,
        updatedAt: fixedNow,
      ),
      now: fixedNow,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AlarmRingFlowPage(
          initialSession: session,
          initialNow: fixedNow,
          mathProblemsOverride: const [
            MathProblem(expression: '6 + 3', answer: 9),
          ],
          onFlowCompleted: (s) => finishedSummary = s,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Start challenge from AlarmRingPage
    await tester.ensureVisible(
      find.byKey(const Key('ring-primary-action-button')),
    );
    await tester.tap(find.byKey(const Key('ring-primary-action-button')));
    await tester.pumpAndSettle();

    // Solve Math Challenge
    expect(find.text('6 + 3 = ?'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('math-key-9')));
    await tester.tap(find.byKey(const Key('math-key-9')));
    await tester.ensureVisible(find.byKey(const Key('math-submit-button')));
    await tester.tap(find.byKey(const Key('math-submit-button')));
    await tester.pumpAndSettle();

    // Lands on completion summary with challenges solved & wakeup check note
    expect(find.byKey(const Key('alarm-completion-summary-card')), findsOneWidget);
    expect(find.text('Selamat Pagi! Kamu Bangun'), findsOneWidget);
    expect(find.text('1/1'), findsOneWidget);
    expect(finishedSummary?.action, AlarmRingAction.startChallenge);
    expect(finishedSummary?.challengesCompleted, 1);
  });

  testWidgets(
      'AlarmRingFlowPage supports Emergency Stop mid-challenge without solving challenges',
      (tester) async {
    final fixedNow = DateTime(2026, 11, 26, 6, 0, 0);
    AlarmCompletionSummary? finishedSummary;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AlarmRingFlowPage(
          initialNow: fixedNow,
          onFlowCompleted: (s) => finishedSummary = s,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Enter challenges
    await tester.ensureVisible(
      find.byKey(const Key('ring-primary-action-button')),
    );
    await tester.tap(find.byKey(const Key('ring-primary-action-button')));
    await tester.pumpAndSettle();

    // Trigger Emergency Stop mid-challenge
    await tester.ensureVisible(
      find.byKey(const Key('ring-emergency-stop-button')),
    );
    await tester.tap(find.byKey(const Key('ring-emergency-stop-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('emergency-stop-confirm-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('alarm-completion-summary-card')), findsOneWidget);
    expect(find.text('Alarm Dihentikan Darurat'), findsOneWidget);
    expect(find.text('Dilewati'), findsOneWidget);
    expect(finishedSummary?.action, AlarmRingAction.emergencyStopped);
    expect(finishedSummary?.challengesCompleted, 0);
  });
}
