import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
      'Selects bundled/local sound, toggles preview, and saves vibration pattern',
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

    // Select bundled sound Classic Bell
    final classicBell = find.byKey(const Key('sound-bundled-classic_bell'));
    await tester.ensureVisible(classicBell);
    await tester.tap(classicBell);
    await tester.pumpAndSettle();
    expect(find.text('Classic Bell'), findsWidgets);

    // Toggle sound preview on and off
    final previewBtn = find.byKey(const Key('sound-preview-button'));
    await tester.ensureVisible(previewBtn);
    await tester.tap(previewBtn);
    await tester.pump();
    expect(find.text('Memutar pratinjau suara...'), findsOneWidget);

    await tester.tap(previewBtn);
    await tester.pump();
    expect(find.text('Suara bawaan WakeQuest'), findsOneWidget);

    // Pick custom local audio file
    final pickFileBtn = find.byKey(const Key('sound-pick-file-button'));
    await tester.ensureVisible(pickFileBtn);
    await tester.tap(pickFileBtn);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('local-audio-semangat_pagi.mp3')));
    await tester.pumpAndSettle();
    expect(find.text('semangat_pagi.mp3'), findsOneWidget);

    // Select STRONG vibration
    final strongVib = find.byKey(const Key('vibration-option-STRONG'));
    await tester.ensureVisible(strongVib);
    await tester.tap(strongVib);
    await tester.pumpAndSettle();

    // Save alarm and verify persisted fields
    await tester.tap(find.byKey(const Key('alarm-form-save-button')));
    await tester.pumpAndSettle();

    expect(repo.alarms.length, 1);
    expect(repo.alarms.first.soundSource, 'FILE');
    expect(repo.alarms.first.soundDisplayName, 'semangat_pagi.mp3');
    expect(repo.alarms.first.vibrationPattern, 'STRONG');
  });
}
