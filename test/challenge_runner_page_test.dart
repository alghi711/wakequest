import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/challenge_runner_page.dart';

void main() {
  testWidgets(
      'ChallengeRunnerPage steps through mock challenge sequence and tracks attempts',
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

    expect(find.text('Tahap 1/3'), findsOneWidget);
    expect(find.text('Math Challenge'), findsOneWidget);
    expect(find.text('Progres 0 dari 3 selesai'), findsOneWidget);

    // Wrong attempt increments attempt counter and shows feedback
    await tester.tap(find.byKey(const Key('challenge-mock-wrong-button')));
    await tester.pumpAndSettle();
    expect(find.text('Percobaan: 1x'), findsOneWidget);
    expect(find.byKey(const Key('challenge-feedback-banner')), findsOneWidget);

    // Complete step 1 -> advances to step 2 (Memory)
    await tester.tap(find.byKey(const Key('challenge-mock-solve-button')));
    await tester.pumpAndSettle();
    expect(find.text('Tahap 2/3'), findsOneWidget);
    expect(find.text('Memory Challenge'), findsOneWidget);

    // Complete step 2 -> advances to step 3 (Typing)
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
