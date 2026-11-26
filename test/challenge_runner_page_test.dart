import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/challenge_runner_page.dart';
import 'package:wakequest/features/challenges/presentation/widgets/math_challenge_panel.dart';

void main() {
  testWidgets(
      'ChallengeRunnerPage steps through Math + remaining mock challenges and tracks attempts',
      (tester) async {
    ChallengeRunResult? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChallengeRunnerPage(
          mathProblemsOverride: const [
            MathProblem(expression: '7 + 5', answer: 12),
          ],
          onCompleted: (r) => result = r,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tahap 1/3'), findsOneWidget);
    expect(find.text('Math Challenge'), findsOneWidget);
    expect(find.text('7 + 5 = ?'), findsOneWidget);
    expect(find.text('Progres 0 dari 3 selesai'), findsOneWidget);

    // Wrong answer via numeric keypad increments attempt counter and shows feedback
    await tester.ensureVisible(find.byKey(const Key('math-key-9')));
    await tester.tap(find.byKey(const Key('math-key-9')));
    await tester.ensureVisible(find.byKey(const Key('math-submit-button')));
    await tester.tap(find.byKey(const Key('math-submit-button')));
    await tester.pumpAndSettle();
    expect(find.text('Percobaan: 1x'), findsOneWidget);
    expect(find.byKey(const Key('challenge-feedback-banner')), findsOneWidget);

    // Correct answer (12) -> advances to step 2 (Memory)
    await tester.ensureVisible(find.byKey(const Key('math-key-1')));
    await tester.tap(find.byKey(const Key('math-key-1')));
    await tester.tap(find.byKey(const Key('math-key-2')));
    await tester.ensureVisible(find.byKey(const Key('math-submit-button')));
    await tester.tap(find.byKey(const Key('math-submit-button')));
    await tester.pumpAndSettle();
    expect(find.text('Tahap 2/3'), findsOneWidget);
    expect(find.text('Memory Challenge'), findsOneWidget);

    // Complete step 2 -> advances to step 3 (Typing)
    await tester.ensureVisible(
      find.byKey(const Key('challenge-mock-solve-button')),
    );
    await tester.tap(find.byKey(const Key('challenge-mock-solve-button')));
    await tester.pumpAndSettle();
    expect(find.text('Tahap 3/3'), findsOneWidget);
    expect(find.text('Typing Challenge'), findsOneWidget);

    // Complete step 3 -> finishes entire sequence
    await tester.tap(find.byKey(const Key('challenge-mock-solve-button')));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.allCompleted, isTrue);
    expect(result!.emergencyStopped, isFalse);
    expect(result!.completedCount, 3);
    expect(result!.totalAttempts, 4);
  });

  testWidgets('MathChallengePanel supports multi-question progression, backspace, and clear',
      (tester) async {
    var completed = false;
    final wrongMessages = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: MathChallengePanel(
              difficulty: ChallengeDifficulty.hard,
              problemsOverride: const [
                MathProblem(expression: '(6 × 4) + 10', answer: 34),
                MathProblem(expression: '15 - 8', answer: 7),
              ],
              onCompleted: () => completed = true,
              onWrongAttempt: wrongMessages.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Soal 1 dari 2'), findsOneWidget);
    expect(find.text('(6 × 4) + 10 = ?'), findsOneWidget);

    // Type 35, backspace -> 3, type 4 -> 34
    await tester.tap(find.byKey(const Key('math-key-3')));
    await tester.tap(find.byKey(const Key('math-key-5')));
    await tester.tap(find.byKey(const Key('math-key-backspace')));
    await tester.tap(find.byKey(const Key('math-key-4')));
    await tester.ensureVisible(find.byKey(const Key('math-submit-button')));
    await tester.tap(find.byKey(const Key('math-submit-button')));
    await tester.pumpAndSettle();

    expect(completed, isFalse);
    expect(find.text('Soal 2 dari 2'), findsOneWidget);
    expect(find.text('15 - 8 = ?'), findsOneWidget);

    // Solve second problem (7)
    await tester.ensureVisible(find.byKey(const Key('math-key-7')));
    await tester.tap(find.byKey(const Key('math-key-7')));
    await tester.ensureVisible(find.byKey(const Key('math-submit-button')));
    await tester.tap(find.byKey(const Key('math-submit-button')));
    await tester.pumpAndSettle();

    expect(completed, isTrue);
    expect(wrongMessages, isEmpty);
  });

  testWidgets('ChallengeRunnerPage keeps Emergency Stop always accessible',
      (tester) async {
    ChallengeRunResult? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChallengeRunnerPage(
          onCompleted: (r) => result = r,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('ring-emergency-stop-button')),
    );
    await tester.tap(find.byKey(const Key('ring-emergency-stop-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('emergency-stop-confirm-button')));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.emergencyStopped, isTrue);
    expect(result!.allCompleted, isFalse);
  });
}
