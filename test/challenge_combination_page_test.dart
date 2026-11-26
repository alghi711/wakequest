import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/challenges/presentation/challenge_combination_page.dart';

void main() {
  testWidgets(
      'ChallengeCombinationPage adds, reorders, tunes difficulty, and returns chained challenges',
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
                      builder: (_) => const ChallengeCombinationPage(),
                    ),
                  );
                },
                child: const Text('Buka Gabung Tantangan'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka Gabung Tantangan'));
    await tester.pumpAndSettle();

    // Starts with 2 mock steps (Math, Memory)
    expect(find.byKey(const Key('combo-overview-card')), findsOneWidget);
    expect(find.byKey(const Key('combo-flow-chain')), findsOneWidget);
    expect(find.byKey(const Key('combo-step-card-0')), findsOneWidget);
    expect(find.byKey(const Key('combo-step-card-1')), findsOneWidget);

    // Add Typing as 3rd step
    await tester.ensureVisible(find.byKey(const Key('combo-add-TYPING')));
    await tester.tap(find.byKey(const Key('combo-add-TYPING')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('combo-step-card-2')), findsOneWidget);

    // Move Typing up above Memory
    await tester.ensureVisible(find.byKey(const Key('combo-move-up-2')));
    await tester.tap(find.byKey(const Key('combo-move-up-2')));
    await tester.pumpAndSettle();

    // Save combination
    await tester.tap(find.byKey(const Key('combo-save-button')));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.length, 3);
    expect(saved![0].type, ChallengeType.math);
    expect(saved![1].type, ChallengeType.typing);
    expect(saved![2].type, ChallengeType.memory);
    expect(saved![1].sequenceOrder, 2);
  });

  testWidgets(
      'MultiChallengePicker filters categories, applies presets, and supports decrement',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ChallengeCombinationPage(),
      ),
    );
    await tester.pumpAndSettle();

    // Filter to Physical challenges only -> QR & Photo visible, Math hidden in picker
    await tester.ensureVisible(find.byKey(const Key('picker-filter-PHYSICAL')));
    await tester.tap(find.byKey(const Key('picker-filter-PHYSICAL')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('combo-add-QR')), findsOneWidget);
    expect(find.byKey(const Key('combo-add-MATH')), findsNothing);

    // Apply Focus preset -> loads 3 steps (Math, Memory, Puzzle)
    await tester.ensureVisible(find.byKey(const Key('combo-preset-focus')));
    await tester.tap(find.byKey(const Key('combo-preset-focus')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('combo-step-card-2')), findsOneWidget);

    // Switch back to All and decrement Math
    await tester.ensureVisible(find.byKey(const Key('picker-filter-ALL')));
    await tester.tap(find.byKey(const Key('picker-filter-ALL')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('combo-dec-MATH')));
    await tester.tap(find.byKey(const Key('combo-dec-MATH')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('combo-step-card-2')), findsNothing);
  });

  testWidgets(
      'SelectedChallengeSummaryCard displays live count, quick pill removal, and clear-all',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ChallengeCombinationPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Daftar Terpilih (2/5)'), findsOneWidget);
    expect(find.byKey(const Key('selected-summary-pill-0')), findsOneWidget);
    expect(find.byKey(const Key('selected-summary-pill-1')), findsOneWidget);

    // Quick remove via summary pill
    await tester.ensureVisible(find.byKey(const Key('selected-summary-remove-0')));
    await tester.tap(find.byKey(const Key('selected-summary-remove-0')));
    await tester.pumpAndSettle();
    expect(find.text('Daftar Terpilih (1/5)'), findsOneWidget);

    // Clear all empties the selected list cleanly
    await tester.ensureVisible(find.byKey(const Key('combo-clear-all-button')));
    await tester.tap(find.byKey(const Key('combo-clear-all-button')));
    await tester.pumpAndSettle();
    expect(find.text('Daftar Terpilih (0/5)'), findsOneWidget);
    expect(find.byKey(const Key('combo-empty-state')), findsOneWidget);
  });

  testWidgets(
      'Supports quick reverse order and sort Mudah->Sulit actions with drag handles',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ChallengeCombinationPage(),
      ),
    );
    await tester.pumpAndSettle();

    // Default mockSample: #1 Math (Sedang), #2 Memory (Mudah)
    expect(find.byKey(const Key('combo-reorderable-list')), findsOneWidget);
    expect(find.byKey(const Key('combo-drag-handle-0')), findsOneWidget);
    expect(find.text('#1 Math · Sedang'), findsOneWidget);
    expect(find.text('#2 Memory · Mudah'), findsOneWidget);

    // Tap "Balik" -> swaps to #1 Memory, #2 Math
    await tester.ensureVisible(
      find.byKey(const Key('combo-reverse-order-button')),
    );
    await tester.tap(find.byKey(const Key('combo-reverse-order-button')));
    await tester.pumpAndSettle();
    expect(find.text('#1 Memory · Mudah'), findsOneWidget);
    expect(find.text('#2 Math · Sedang'), findsOneWidget);

    // Reverse back so Hard/Medium comes first, then sort Mudah->Sulit
    await tester.tap(find.byKey(const Key('combo-reverse-order-button')));
    await tester.pumpAndSettle();
    expect(find.text('#1 Math · Sedang'), findsOneWidget);

    await tester.tap(find.byKey(const Key('combo-sort-difficulty-button')));
    await tester.pumpAndSettle();
    expect(find.text('#1 Memory · Mudah'), findsOneWidget);
    expect(find.text('#2 Math · Sedang'), findsOneWidget);
  });

  testWidgets(
      'Toggles required/optional flag per challenge and persists it on save',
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
                      builder: (_) => const ChallengeCombinationPage(),
                    ),
                  );
                },
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();

    // Initially both steps are required (2 wajib)
    expect(find.textContaining('(2 wajib)'), findsOneWidget);
    expect(find.byKey(const Key('combo-required-switch-1')), findsOneWidget);

    // Toggle step 1 (Memory) to optional
    await tester.ensureVisible(
      find.byKey(const Key('combo-required-switch-1')),
    );
    await tester.tap(find.byKey(const Key('combo-required-switch-1')));
    await tester.pumpAndSettle();

    expect(find.text('Opsional'), findsOneWidget);
    expect(find.textContaining('(1 wajib)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('combo-save-button')));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved![0].isRequired, isTrue);
    expect(saved![1].isRequired, isFalse);
  });

  testWidgets(
      'Test-drive buttons launch ChallengeRunnerPage and full AlarmRingFlowPage cleanly',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ChallengeCombinationPage(),
      ),
    );
    await tester.pumpAndSettle();

    // Launch ChallengeRunnerPage directly via "Uji Tantangan"
    await tester.ensureVisible(
      find.byKey(const Key('combo-test-challenges-button')),
    );
    await tester.tap(find.byKey(const Key('combo-test-challenges-button')));
    await tester.pumpAndSettle();
    expect(find.text('Tantangan Bangun'), findsOneWidget);

    // Exit challenge simulation via Emergency Stop -> returns to combo page with banner
    await tester.ensureVisible(
      find.byKey(const Key('ring-emergency-stop-button')),
    );
    await tester.tap(find.byKey(const Key('ring-emergency-stop-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('emergency-stop-confirm-button')));
    await tester.pumpAndSettle();
    expect(find.text('Gabung Tantangan'), findsOneWidget);
    expect(
      find.byKey(const Key('combo-last-simulation-banner')),
      findsOneWidget,
    );

    // Re-open simulation and use the Simulation Back button -> returns cleanly preserving draft
    await tester.ensureVisible(
      find.byKey(const Key('combo-test-challenges-button')),
    );
    await tester.tap(find.byKey(const Key('combo-test-challenges-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('seq-simulation-back-button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('seq-simulation-back-button')));
    await tester.pumpAndSettle();
    expect(find.text('Gabung Tantangan'), findsOneWidget);
    expect(find.text('Daftar Terpilih (2/5)'), findsOneWidget);

    // Launch full AlarmRingFlowPage via "Simulasi Alarm"
    await tester.ensureVisible(
      find.byKey(const Key('combo-test-full-alarm-button')),
    );
    await tester.tap(find.byKey(const Key('combo-test-full-alarm-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ring-clock-hero')), findsOneWidget);
  });
}
