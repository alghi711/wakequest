import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/sequential_challenge_runner_page.dart';
import 'package:wakequest/features/challenges/presentation/widgets/math_challenge_panel.dart';

void main() {
  testWidgets(
      'SequentialChallengeRunnerPage advances through required and optional steps to completion',
      (tester) async {
    ChallengeRunResult? finished;
    const session = ChallengeRunSession(
      alarmLabel: 'Rangkaian Pagi',
      challenges: [
        AlarmChallengeConfig(
          id: 1,
          type: ChallengeType.math,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 1,
          isRequired: true,
        ),
        AlarmChallengeConfig(
          id: 2,
          type: ChallengeType.typing,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 2,
          isRequired: false,
        ),
        AlarmChallengeConfig(
          id: 3,
          type: ChallengeType.qr,
          difficulty: ChallengeDifficulty.medium,
          sequenceOrder: 3,
          isRequired: true,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: SequentialChallengeRunnerPage(
          session: session,
          autoTickElapsed: false,
          mathProblemsOverride: const [
            MathProblem(expression: '4 + 4', answer: 8),
          ],
          onFinished: (r) => finished = r,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('seq-timeline-card')), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('Rangkaian: 0/3 selesai'), findsOneWidget);

    // Step 1: Solve Math (8)
    await tester.ensureVisible(find.byKey(const Key('math-key-8')));
    await tester.tap(find.byKey(const Key('math-key-8')));
    await tester.ensureVisible(find.byKey(const Key('math-submit-button')));
    await tester.tap(find.byKey(const Key('math-submit-button')));
    await tester.pumpAndSettle();

    // Step 2: Optional Typing -> skip button visible
    expect(find.text('2/3'), findsOneWidget);
    expect(find.byKey(const Key('seq-skip-optional-button')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('seq-skip-optional-button')),
    );
    await tester.tap(find.byKey(const Key('seq-skip-optional-button')));
    await tester.pumpAndSettle();

    // Step 3: Contextual QR mock solve
    expect(find.text('3/3'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('seq-contextual-mock-solve')),
    );
    await tester.tap(find.byKey(const Key('seq-contextual-mock-solve')));
    await tester.pumpAndSettle();

    expect(finished, isNotNull);
    expect(finished!.allCompleted, isTrue);
    expect(finished!.completedCount, 3);
    expect(finished!.emergencyStopped, isFalse);
  });
}
