import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';
import 'package:wakequest/features/qr_photo/presentation/qr_challenge_panel.dart';

void main() {
  testWidgets(
      'QrChallengePanel rejects wrong QR, shows feedback, then completes on matching QR',
      (tester) async {
    var completed = false;
    final errors = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: QrChallengePanel(
              expectedTarget: QrTargetDraft.sampleTemplates.first,
              onCompleted: () => completed = true,
              onWrongAttempt: errors.add,
            ),
          ),
        ),
      ),
    );

    expect(find.text('QR Kamar Mandi'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('qr-simulate-wrong-btn')));
    await tester.pumpAndSettle();
    expect(completed, isFalse);
    expect(errors, hasLength(1));
    expect(find.textContaining('QR salah terdeteksi'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('qr-simulate-match-btn')));
    await tester.pumpAndSettle();
    expect(completed, isTrue);
    expect(find.text('QR Cocok! Alarm siap dimatikan.'), findsOneWidget);
  });

  testWidgets(
      'QrChallengeRingPage shows fallback CTA when camera blocked and keeps Emergency Stop accessible',
      (tester) async {
    var fallbackTriggered = false;
    var emergencyTriggered = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: QrChallengeRingPage(
          alarmLabel: 'Bangun Subuh',
          expectedTarget: QrTargetDraft.sampleTemplates.first,
          cameraPermissionGranted: false,
          onSwitchToFallback: () => fallbackTriggered = true,
          onEmergencyStop: () => emergencyTriggered = true,
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('qr-camera-fallback-btn')));
    await tester.pumpAndSettle();
    expect(fallbackTriggered, isTrue);

    await tester.tap(find.byKey(const ValueKey('qr-ring-emergency-stop-btn')));
    await tester.pumpAndSettle();
    expect(emergencyTriggered, isTrue);
  });
}
