import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/alarms/presentation/widgets/alarm_card.dart';

void main() {
  testWidgets(
      'AlarmCard renders full alarm metadata, ordered challenges, and actions',
      (WidgetTester tester) async {
    final now = DateTime(2026, 11, 26, 5, 0);
    final alarm = Alarm(
      id: 10,
      label: 'Bangun Pagi',
      hour: 6,
      minute: 15,
      daysOfWeek: const [1, 2, 3, 4, 5],
      repeatEnabled: true,
      enabled: true,
      soundSource: 'BUNDLED',
      soundUri: 'morning_breeze',
      vibrationPattern: 'HEARTBEAT',
      gentleWakeEnabled: true,
      volumeStart: 15,
      volumeMax: 75,
      snoozeDurationMin: 5,
      snoozeMax: 2,
      wakeupCheckDelayMin: 5,
      challenges: const [
        AlarmChallengeConfig(
          id: 2,
          type: ChallengeType.typing,
          difficulty: ChallengeDifficulty.easy,
          sequenceOrder: 2,
        ),
        AlarmChallengeConfig(
          id: 1,
          type: ChallengeType.math,
          difficulty: ChallengeDifficulty.hard,
          sequenceOrder: 1,
        ),
      ],
      createdAt: now,
      updatedAt: now,
    );

    var duplicated = false;
    var deleted = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: AlarmCard(
            alarm: alarm,
            now: now,
            onToggle: (_) {},
            onTap: () {},
            onDuplicate: () => duplicated = true,
            onDelete: () => deleted = true,
          ),
        ),
      ),
    );

    expect(find.text('Bangun Pagi'), findsOneWidget);
    expect(find.text('06:15'), findsOneWidget);
    expect(find.text('Morning Breeze'), findsOneWidget);
    expect(find.text('Pola Detak'), findsOneWidget);
    expect(find.text('1. Math · Sulit'), findsOneWidget);
    expect(find.text('2. Typing · Mudah'), findsOneWidget);
    expect(find.text('Gentle 15–75%'), findsOneWidget);
    expect(find.text('Cek 5m'), findsOneWidget);
    expect(find.text('Snooze 5m ×2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('alarm-menu-10')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplikat alarm'));
    await tester.pumpAndSettle();
    expect(duplicated, isTrue);

    await tester.tap(find.byKey(const Key('alarm-menu-10')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus alarm'));
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
  });
}
