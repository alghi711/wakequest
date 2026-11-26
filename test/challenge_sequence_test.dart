import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/main.dart';

PermissionRepository _grantedPermissions() => MockPermissionRepository(
      initialStates: {
        for (final type in AppPermissionType.values) type: true,
      },
    );

void main() {
  testWidgets(
      'Adds multiple challenges, adjusts difficulty, reorders sequence, and saves',
      (WidgetTester tester) async {
    final repo = MockAlarmRepository(initialAlarms: const []);
    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: repo,
        permissionRepository: _grantedPermissions(),
      ),
    );

    await tester.tap(find.byKey(const Key('add-alarm-fab')));
    await tester.pumpAndSettle();

    // Default has 1 Math challenge; change its difficulty to Hard
    final hardChip = find.byKey(const Key('challenge-diff-0-hard'));
    await tester.ensureVisible(hardChip);
    await tester.tap(hardChip);
    await tester.pumpAndSettle();

    // Add Typing challenge as step 2
    final addChallengeBtn = find.byKey(const Key('add-challenge-button'));
    await tester.ensureVisible(addChallengeBtn);
    await tester.tap(addChallengeBtn);
    await tester.pumpAndSettle();

    final pickTyping = find.byKey(const Key('pick-challenge-typing'));
    await tester.ensureVisible(pickTyping);
    await tester.tap(pickTyping);
    await tester.pumpAndSettle();

    // Move Typing (index 1) up to index 0
    final moveUpBtn = find.byKey(const Key('challenge-up-1'));
    await tester.ensureVisible(moveUpBtn);
    await tester.tap(moveUpBtn);
    await tester.pumpAndSettle();

    // Save alarm
    await tester.tap(find.byKey(const Key('alarm-form-save-button')));
    await tester.pumpAndSettle();

    expect(repo.alarms.length, 1);
    final savedChallenges = repo.alarms.first.challenges;
    expect(savedChallenges.length, 2);
    expect(savedChallenges[0].type, ChallengeType.typing);
    expect(savedChallenges[0].sequenceOrder, 1);
    expect(savedChallenges[1].type, ChallengeType.math);
    expect(savedChallenges[1].difficulty, ChallengeDifficulty.hard);
    expect(savedChallenges[1].sequenceOrder, 2);
  });
}
