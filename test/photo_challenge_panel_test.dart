import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';
import 'package:wakequest/features/qr_photo/presentation/photo_challenge_panel.dart';

void main() {
  testWidgets(
      'PhotoChallengePanel displays confidence validation feedback on mismatch then completes on match',
      (tester) async {
    var completed = false;
    final errors = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: PhotoChallengePanel(
              target: PhotoTargetDraft.defaultTarget(),
              onCompleted: () => completed = true,
              onWrongAttempt: errors.add,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Foto: Cangkir / Gelas'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('photo-simulate-low-confidence-btn')),
    );
    await tester.pumpAndSettle();
    expect(completed, isFalse);
    expect(errors, hasLength(1));
    expect(find.byKey(const ValueKey('photo-validation-feedback-card')), findsOneWidget);
    expect(find.textContaining('Bantal'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('photo-simulate-match-btn')));
    await tester.pumpAndSettle();
    expect(completed, isTrue);
    expect(find.text('VALIDASI BERHASIL'), findsOneWidget);
  });

  testWidgets(
      'PhotoChallengeRingPage supports camera fallback and unconditional Emergency Stop',
      (tester) async {
    var fallbackCalled = false;
    var emergencyCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PhotoChallengeRingPage(
          alarmLabel: 'Olahraga Pagi',
          target: PhotoTargetDraft.defaultTarget(),
          cameraPermissionGranted: false,
          onSwitchToFallback: () => fallbackCalled = true,
          onEmergencyStop: () => emergencyCalled = true,
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('photo-camera-fallback-btn')));
    await tester.pumpAndSettle();
    expect(fallbackCalled, isTrue);

    await tester.tap(find.byKey(const ValueKey('photo-ring-emergency-stop-btn')));
    await tester.pumpAndSettle();
    expect(emergencyCalled, isTrue);
  });
}
