import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/alarms/presentation/widgets/challenge_sequence_section.dart';
import 'package:wakequest/features/challenges/models/challenge_run_state.dart';
import 'package:wakequest/features/challenges/presentation/challenge_runner_page.dart';

class _ChallengeSectionHost extends StatefulWidget {
  const _ChallengeSectionHost();

  @override
  State<_ChallengeSectionHost> createState() => _ChallengeSectionHostState();
}

class _ChallengeSectionHostState extends State<_ChallengeSectionHost> {
  List<AlarmChallengeConfig> _challenges = const [];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ChallengeSequenceSection(
          challenges: _challenges,
          onChanged: (next) => setState(() => _challenges = next),
        ),
      ),
    );
  }
}

void main() {
  testWidgets(
      'toggling QR & Photo shows empty-target warning and clears warning after setup',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const _ChallengeSectionHost(),
      ),
    );

    // Toggle QR on -> immediate empty-target warning appears
    await tester.tap(find.byKey(const Key('toggle-qr-challenge-chip')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('challenge-empty-target-warning-0')),
      findsOneWidget,
    );

    // Tap "Atur" -> opens QrPhotoSetupPage, pick preset & save
    await tester.tap(find.byKey(const Key('configure-qr-photo-0')));
    await tester.pumpAndSettle();

    final preset = find.byKey(const ValueKey('qr-preset-1'));
    await tester.ensureVisible(preset);
    await tester.pumpAndSettle();
    await tester.tap(preset);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('qr-photo-save-btn')));
    await tester.pumpAndSettle();

    // Empty-target warning cleared and target tag displayed!
    expect(
      find.byKey(const Key('challenge-empty-target-warning-0')),
      findsNothing,
    );
    expect(find.text('Target: QR Kamar Mandi'), findsOneWidget);
  });

  testWidgets('ChallengeRunnerPage executes QR + Photo sequence end-to-end',
      (tester) async {
    ChallengeRunResult? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ChallengeRunnerPage(
          session: const ChallengeRunSession(
            alarmLabel: 'Alarm Kamera',
            challenges: [
              AlarmChallengeConfig(
                id: 1,
                type: ChallengeType.qr,
                sequenceOrder: 1,
                config: {
                  'qrLabel': 'QR Dapur',
                  'qrValue': 'WAKEQUEST-KITCHEN-01',
                },
              ),
              AlarmChallengeConfig(
                id: 2,
                type: ChallengeType.photo,
                sequenceOrder: 2,
                config: {
                  'targetLabel': 'cup',
                  'displayName': 'Cangkir / Gelas',
                  'confidenceThreshold': 0.65,
                },
              ),
            ],
          ),
          onCompleted: (r) => result = r,
        ),
      ),
    );

    expect(find.text('QR Dapur'), findsOneWidget);
    final matchQr = find.byKey(const ValueKey('qr-simulate-match-btn'));
    await tester.ensureVisible(matchQr);
    await tester.tap(matchQr);
    await tester.pumpAndSettle();

    expect(find.text('Foto: Cangkir / Gelas'), findsOneWidget);
    final matchPhoto = find.byKey(const ValueKey('photo-simulate-match-btn'));
    await tester.ensureVisible(matchPhoto);
    await tester.tap(matchPhoto);
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.allCompleted, isTrue);
    expect(result!.completedCount, 2);
  });
}
