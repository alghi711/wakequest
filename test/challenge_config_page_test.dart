import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/presentation/challenge_config_page.dart';

void main() {
  testWidgets(
      'ChallengeConfigPage adds challenges, tunes difficulty, reorders, and returns saved list',
      (tester) async {
    List<AlarmChallengeConfig>? saved;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  saved = await Navigator.of(context)
                      .push<List<AlarmChallengeConfig>>(
                    MaterialPageRoute(
                      builder: (_) => const ChallengeConfigPage(
                        alarmLabel: 'Bangun Kuliah',
                      ),
                    ),
                  );
                },
                child: const Text('Buka Pengaturan Tantangan'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka Pengaturan Tantangan'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('challenge-config-empty')), findsOneWidget);

    // Add Math and Puzzle from catalog
    await tester.ensureVisible(find.byKey(const Key('config-catalog-MATH')));
    await tester.tap(find.byKey(const Key('config-catalog-MATH')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('config-catalog-PUZZLE')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('config-catalog-PUZZLE')));
    await tester.pumpAndSettle();

    expect(find.text('2/4 Tantangan Dipilih'), findsOneWidget);

    // Change Puzzle (index 1) difficulty to HARD
    await tester.ensureVisible(find.byKey(const Key('config-diff-1-HARD')));
    await tester.tap(find.byKey(const Key('config-diff-1-HARD')));
    await tester.pumpAndSettle();

    // Move Puzzle up to index 0
    await tester.ensureVisible(find.byKey(const Key('config-move-up-1')));
    await tester.tap(find.byKey(const Key('config-move-up-1')));
    await tester.pumpAndSettle();

    // Save
    await tester.tap(find.byKey(const Key('config-save-challenges-button')));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.length, 2);
    expect(saved![0].type, ChallengeType.puzzle);
    expect(saved![0].difficulty, ChallengeDifficulty.hard);
    expect(saved![0].sequenceOrder, 1);
    expect(saved![1].type, ChallengeType.math);
    expect(saved![1].sequenceOrder, 2);
  });
}
