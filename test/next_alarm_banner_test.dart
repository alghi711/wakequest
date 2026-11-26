import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/alarms/presentation/widgets/next_alarm_banner.dart';

void main() {
  group('AlarmCountdown calculation', () {
    test('calculates hours, minutes, and seconds for same-day alarm', () {
      final ref = DateTime(2026, 11, 26, 7, 15, 20); // Thursday
      final alarm = Alarm(
        id: 1,
        label: 'Meeting Pagi',
        hour: 9,
        minute: 30,
        enabled: true,
        createdAt: ref,
        updatedAt: ref,
      );

      final cd = alarm.countdown(ref)!;
      expect(cd.days, 0);
      expect(cd.hours, 2);
      expect(cd.minutes, 14);
      expect(cd.seconds, 40);
      expect(cd.targetScheduleLabel(ref), 'Hari ini');
      expect(cd.detailedText, '2 jam 14 menit lagi');
    });

    test('rolls over to tomorrow when today time already passed', () {
      final ref = DateTime(2026, 11, 26, 22, 0, 0);
      final alarm = Alarm(
        id: 2,
        label: 'Bangun Subuh',
        hour: 5,
        minute: 30,
        enabled: true,
        createdAt: ref,
        updatedAt: ref,
      );

      final cd = alarm.countdown(ref)!;
      expect(cd.days, 0);
      expect(cd.hours, 7);
      expect(cd.minutes, 30);
      expect(cd.seconds, 0);
      expect(cd.targetScheduleLabel(ref), 'Besok');
    });

    test('skips weekend for weekday repeating alarm', () {
      final ref = DateTime(2026, 11, 28, 10, 0, 0); // Saturday
      final alarm = Alarm(
        id: 3,
        label: 'Hari Kerja',
        hour: 6,
        minute: 0,
        daysOfWeek: const [1, 2, 3, 4, 5],
        repeatEnabled: true,
        enabled: true,
        createdAt: ref,
        updatedAt: ref,
      );

      final cd = alarm.countdown(ref)!;
      expect(cd.days, 1);
      expect(cd.hours, 20);
      expect(cd.minutes, 0);
      expect(cd.targetScheduleLabel(ref), 'Senin');
    });
  });

  testWidgets('NextAlarmBanner renders countdown segments and challenge chips',
      (WidgetTester tester) async {
    final now = DateTime(2026, 11, 26, 7, 0, 0);
    final alarm = Alarm(
      id: 1,
      label: 'Bangun Pagi',
      hour: 7,
      minute: 45,
      enabled: true,
      challenges: const [
        AlarmChallengeConfig(
          id: 1,
          type: ChallengeType.math,
          difficulty: ChallengeDifficulty.medium,
          sequenceOrder: 1,
        ),
      ],
      createdAt: now,
      updatedAt: now,
    );

    Alarm? tapped;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: NextAlarmBanner(
            nextAlarm: alarm,
            activeCount: 1,
            totalCount: 2,
            now: now,
            onTapAlarm: (a) => tapped = a,
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('next-alarm-time')), findsOneWidget);
    expect(find.text('07:45'), findsOneWidget);
    expect(find.text('Hari ini · Bangun Pagi'), findsOneWidget);
    expect(find.text('45 menit 0 detik lagi'), findsOneWidget);
    expect(find.byKey(const Key('countdown-segments')), findsOneWidget);
    expect(find.text('Math · Sedang'), findsOneWidget);

    await tester.tap(find.byKey(const Key('next-alarm-card')));
    expect(tapped?.id, 1);
  });
}
