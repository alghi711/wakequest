import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/challenge_runner_page.dart';
import 'package:wakequest/features/challenges/presentation/widgets/math_challenge_panel.dart';
import 'package:wakequest/features/challenges/presentation/widgets/memory_challenge_panel.dart';
import 'package:wakequest/features/challenges/presentation/widgets/typing_challenge_panel.dart';

void main() {
  testWidgets(
      'ChallengeRunnerPage steps through Math + Memory + Typing challenges and tracks attempts',
      (tester) async {
    ChallengeRunResult? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChallengeRunnerPage(
          mathProblemsOverride: const [
            MathProblem(expression: '7 + 5', answer: 12),
          ],
          memorySequenceOverride: const [1, 3, 2],
          memoryAutoHide: false,
          typingSentenceOverride: 'Pagi ini aku bangun segar',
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

    // Complete step 2 (Memory: 1 -> 3 -> 2)
    await tester.ensureVisible(find.byKey(const Key('memory-ready-button')));
    await tester.tap(find.byKey(const Key('memory-ready-button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('memory-tile-1')));
    await tester.tap(find.byKey(const Key('memory-tile-1')));
    await tester.tap(find.byKey(const Key('memory-tile-3')));
    await tester.tap(find.byKey(const Key('memory-tile-2')));
    await tester.pumpAndSettle();
    expect(find.text('Tahap 3/3'), findsOneWidget);
    expect(find.text('Typing Challenge'), findsOneWidget);

    // Complete step 3 (Typing) -> finishes entire sequence
    await tester.ensureVisible(find.byKey(const Key('typing-input-field')));
    await tester.enterText(
      find.byKey(const Key('typing-input-field')),
      'pagi ini aku bangun segar',
    );
    await tester.ensureVisible(find.byKey(const Key('typing-submit-button')));
    await tester.tap(find.byKey(const Key('typing-submit-button')));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.allCompleted, isTrue);
    expect(result!.emergencyStopped, isFalse);
    expect(result!.completedCount, 3);
    expect(result!.totalAttempts, 4);
  });

  testWidgets(
      'TypingChallengePanel enforces exact case on hard difficulty and shows character progress',
      (tester) async {
    var completed = false;
    final errors = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: TypingChallengePanel(
              difficulty: ChallengeDifficulty.hard,
              sentenceOverride: 'Bangun Pagi!',
              onCompleted: () => completed = true,
              onWrongAttempt: errors.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Lowercase fails on hard difficulty
    await tester.enterText(
      find.byKey(const Key('typing-input-field')),
      'bangun pagi!',
    );
    await tester.tap(find.byKey(const Key('typing-submit-button')));
    await tester.pumpAndSettle();
    expect(completed, isFalse);
    expect(errors.length, 1);

    // Exact match passes
    await tester.enterText(
      find.byKey(const Key('typing-input-field')),
      'Bangun Pagi!',
    );
    await tester.pumpAndSettle();
    expect(find.text('12/12 karakter cocok'), findsOneWidget);
    await tester.tap(find.byKey(const Key('typing-submit-button')));
    await tester.pumpAndSettle();
    expect(completed, isTrue);
  });

  testWidgets(
      'MemoryChallengePanel handles wrong tap reset and replay sequence cleanly',
      (tester) async {
    var completed = false;
    final errors = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: MemoryChallengePanel(
              difficulty: ChallengeDifficulty.medium,
              sequenceOverride: const [2, 4, 1],
              autoHide: false,
              onCompleted: () => completed = true,
              onWrongAttempt: errors.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Start recall phase
    await tester.tap(find.byKey(const Key('memory-ready-button')));
    await tester.pumpAndSettle();

    // Tap wrong tile first -> triggers error and resets progress
    await tester.tap(find.byKey(const Key('memory-tile-1')));
    await tester.pumpAndSettle();
    expect(errors.length, 1);

    // Replay sequence button returns to memorize phase
    await tester.tap(find.byKey(const Key('memory-replay-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('memory-ready-button')), findsOneWidget);

    // Recall correctly: 2 -> 4 -> 1
    await tester.tap(find.byKey(const Key('memory-ready-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('memory-tile-2')));
    await tester.tap(find.byKey(const Key('memory-tile-4')));
    await tester.tap(find.byKey(const Key('memory-tile-1')));
    await tester.pumpAndSettle();

    expect(completed, isTrue);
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
