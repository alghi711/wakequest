import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/settings/presentation/widgets/camera_audio_permission_card.dart';

void main() {
  testWidgets(
      'CameraAudioPermissionCard displays camera and audio status tiles and triggers callbacks',
      (tester) async {
    var cameraTapped = 0;
    var audioTapped = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: CameraAudioPermissionCard(
              cameraGranted: true,
              audioStorageGranted: false,
              onRequestCamera: () => cameraTapped++,
              onRequestAudioStorage: () => audioTapped++,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Akses Kamera (QR & Foto)'), findsOneWidget);
    expect(find.text('Akses Audio Penyimpanan HP'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('media-perm-camera-btn')));
    await tester.tap(find.byKey(const ValueKey('media-perm-audio-btn')));
    await tester.pumpAndSettle();

    expect(cameraTapped, 1);
    expect(audioTapped, 1);
  });
}
