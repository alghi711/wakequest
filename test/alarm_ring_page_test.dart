import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/features/ringing/models/alarm_ring_session.dart';
import 'package:wakequest/features/ringing/presentation/alarm_ring_page.dart';
import 'package:wakequest/features/ringing/presentation/widgets/alarm_completion_summary_sheet.dart';
import 'package:wakequest/features/ringing/presentation/widgets/wakeup_check_dialog.dart';

void main() {
  testWidgets(
      'AlarmRingPage renders full-screen mock alarm clock, challenges, snooze, and emergency stop',
      (tester) async {
    final fixedNow = DateTime(2026, 11, 26, 5, 30, 42);
    AlarmRingSession? startedChallenge;
    AlarmRingSession? snoozed;
    AlarmRingSession? emergencyStopped;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AlarmRingPage(
          initialNow: fixedNow,
          onStartChallenge: (s) => startedChallenge = s,
          onSnooze: (s) => snoozed = s,
          onEmergencyStop: (s) => emergencyStopped = s,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ring-clock-time')), findsOneWidget);
    expect(find.text('05:30'), findsOneWidget);
    expect(find.text(':42'), findsOneWidget);
    expect(find.text('Kamis, 26 November 2026'), findsOneWidget);
    expect(find.text('Bangun Subuh & Olahraga'), findsOneWidget);
    expect(find.text('Mulai Tantangan (2)'), findsOneWidget);
    expect(find.text('Hentikan Darurat (Tanpa Tantangan)'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('ring-primary-action-button')),
    );
    await tester.tap(find.byKey(const Key('ring-primary-action-button')));
    await tester.pumpAndSettle();
    expect(startedChallenge, isNotNull);

    await tester.ensureVisible(find.byKey(const Key('ring-snooze-button')));
    await tester.tap(find.byKey(const Key('ring-snooze-button')));
    await tester.pumpAndSettle();
    expect(snoozed?.snoozeUsed, 1);

    await tester.ensureVisible(
      find.byKey(const Key('ring-emergency-stop-button')),
    );
    expect(find.byKey(const Key('ring-emergency-safety-note')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ring-emergency-stop-button')));
    await tester.pumpAndSettle();

    // Emergency confirmation dialog allows cancel or instant confirm without challenges
    expect(find.byKey(const Key('emergency-stop-confirm-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('emergency-stop-cancel-button')));
    await tester.pumpAndSettle();
    expect(emergencyStopped, isNull);

    await tester.tap(find.byKey(const Key('ring-emergency-stop-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('emergency-stop-confirm-button')));
    await tester.pumpAndSettle();
    expect(emergencyStopped, isNotNull);
    expect(emergencyStopped!.isSoundPlaying, isFalse);
    expect(emergencyStopped!.isVibrating, isFalse);
  });

  testWidgets('AlarmRingPage supports direct dismiss when alarm has no challenges',
      (tester) async {
    final fixedNow = DateTime(2026, 11, 26, 7, 0, 0);
    AlarmRingSession? dismissed;
    final noChallengeSession = AlarmRingSession.fromAlarm(
      Alarm(
        id: 2,
        label: 'Alarm Santai',
        hour: 7,
        minute: 0,
        snoozeMax: 0,
        challenges: const [],
        createdAt: fixedNow,
        updatedAt: fixedNow,
      ),
      now: fixedNow,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AlarmRingPage(
          session: noChallengeSession,
          initialNow: fixedNow,
          onDismissDirect: (s) => dismissed = s,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Matikan Alarm'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('ring-primary-action-button')),
    );
    await tester.tap(find.byKey(const Key('ring-primary-action-button')));
    await tester.pumpAndSettle();
    expect(dismissed, isNotNull);
  });

  testWidgets(
      'GentleWakePanel ramps volume incrementally without exceeding safe volumeMax',
      (tester) async {
    final fixedNow = DateTime(2026, 11, 26, 5, 30, 0);
    final session = AlarmRingSession.fromAlarm(
      Alarm(
        id: 5,
        label: 'Gentle Test',
        hour: 5,
        minute: 30,
        gentleWakeEnabled: true,
        volumeStart: 65,
        volumeMax: 80,
        createdAt: fixedNow,
        updatedAt: fixedNow,
      ),
      now: fixedNow,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AlarmRingPage(session: session, initialNow: fixedNow),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('gentle-wake-panel')), findsOneWidget);
    expect(find.text('Volume saat ini: 65%'), findsOneWidget);
    expect(find.text('Naik Bertahap'), findsOneWidget);

    // Pause and resume ramp toggle
    await tester.ensureVisible(
      find.byKey(const Key('gentle-wake-pause-ramp-button')),
    );
    await tester.tap(find.byKey(const Key('gentle-wake-pause-ramp-button')));
    await tester.pumpAndSettle();
    expect(find.text('Ramp Dijeda'), findsOneWidget);

    // Step volume +10% -> 75%
    await tester.tap(find.byKey(const Key('gentle-wake-step-button')));
    await tester.pumpAndSettle();
    expect(find.text('Volume saat ini: 75%'), findsOneWidget);

    // Step volume +10% again -> capped safely at 80%
    await tester.tap(find.byKey(const Key('gentle-wake-step-button')));
    await tester.pumpAndSettle();
    expect(find.text('Volume saat ini: 80%'), findsOneWidget);
    expect(find.text('Batas Aman Tercapai'), findsOneWidget);
  });

  testWidgets(
      'SmartSnoozeControl decrements remaining slots and locks once snoozeMax is reached',
      (tester) async {
    final fixedNow = DateTime(2026, 11, 26, 6, 0, 0);
    var snoozeCalls = 0;
    final session = AlarmRingSession.fromAlarm(
      Alarm(
        id: 8,
        label: 'Kuliah Pagi',
        hour: 6,
        minute: 0,
        snoozeDurationMin: 5,
        snoozeMax: 2,
        createdAt: fixedNow,
        updatedAt: fixedNow,
      ),
      now: fixedNow,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AlarmRingPage(
          session: session,
          initialNow: fixedNow,
          onSnooze: (_) => snoozeCalls++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('smart-snooze-control')), findsOneWidget);
    expect(find.text('Sisa 2/2'), findsOneWidget);
    expect(find.text('Berbunyi lagi pukul 06:05 (+5 mnt)'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('ring-snooze-button')));
    await tester.tap(find.byKey(const Key('ring-snooze-button')));
    await tester.pumpAndSettle();
    expect(snoozeCalls, 1);
    expect(find.text('Sisa 1/2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ring-snooze-button')));
    await tester.pumpAndSettle();
    expect(snoozeCalls, 2);
    expect(find.text('Sisa 0/2'), findsOneWidget);
    expect(
      find.byKey(const Key('ring-snooze-exhausted-banner')),
      findsOneWidget,
    );

    // Further tap is blocked because button is disabled
    await tester.tap(find.byKey(const Key('ring-snooze-button')));
    await tester.pumpAndSettle();
    expect(snoozeCalls, 2);
  });

  testWidgets(
      'WakeUpCheckDialog confirms awake state and supports timeout re-ring simulation',
      (tester) async {
    final fixedNow = DateTime(2026, 11, 26, 5, 35, 0);
    final outcomes = <WakeUpCheckOutcome>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AlarmRingPage(
          initialNow: fixedNow,
          onWakeUpCheckResult: outcomes.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ring-wakeup-check-banner')), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('ring-wakeup-check-preview-button')),
    );
    await tester.tap(find.byKey(const Key('ring-wakeup-check-preview-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('wakeup-check-dialog')), findsOneWidget);
    expect(find.text('00:30'), findsOneWidget);

    await tester.tap(find.byKey(const Key('wakeup-check-confirm-button')));
    await tester.pumpAndSettle();
    expect(outcomes.last, WakeUpCheckOutcome.confirmedAwake);

    // Reopen and simulate timeout -> re-ring outcome
    await tester.tap(find.byKey(const Key('ring-wakeup-check-preview-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wakeup-check-timeout-sim-button')));
    await tester.pumpAndSettle();
    expect(outcomes.last, WakeUpCheckOutcome.timedOutReRing);
  });

  testWidgets(
      'Displays full-screen intent permission fallback banner when permission is missing',
      (tester) async {
    final fixedNow = DateTime(2026, 11, 26, 5, 30, 0);
    var requestedSettings = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AlarmRingPage(
          initialNow: fixedNow,
          fullScreenIntentGranted: false,
          onRequestFullScreenPermission: () => requestedSettings = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('fullscreen-fallback-card')), findsOneWidget);
    expect(
      find.byKey(const Key('fullscreen-fallback-notification-preview')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('fullscreen-fallback-grant-button')));
    await tester.pumpAndSettle();
    expect(requestedSettings, isTrue);

    await tester.tap(
      find.byKey(const Key('fullscreen-fallback-dismiss-button')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fullscreen-fallback-card')), findsNothing);
  });

  testWidgets(
      'AlarmCompletionSummarySheet displays wake time, snooze count, challenge results, and actions',
      (tester) async {
    var routineOpened = false;
    var donePressed = false;
    final summary = AlarmCompletionSummary.mockSample(
      now: DateTime(2026, 11, 26, 5, 32, 0),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: AlarmCompletionSummarySheet(
            summary: summary,
            onStartMorningRoutine: () => routineOpened = true,
            onDone: () => donePressed = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('alarm-completion-summary-card')),
      findsOneWidget,
    );
    expect(find.text('Selamat Pagi! Kamu Bangun'), findsOneWidget);
    expect(find.text('05:32'), findsOneWidget);
    expect(find.text('1x'), findsOneWidget);
    expect(find.text('2/2'), findsOneWidget);
    expect(
      find.byKey(const Key('summary-wakeup-check-status')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('summary-open-routine-button')));
    await tester.pumpAndSettle();
    expect(routineOpened, isTrue);

    await tester.tap(find.byKey(const Key('summary-done-button')));
    await tester.pumpAndSettle();
    expect(donePressed, isTrue);
  });
}
