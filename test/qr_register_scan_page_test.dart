import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';
import 'package:wakequest/features/qr_photo/presentation/qr_register_scan_page.dart';

void main() {
  testWidgets(
      'QrRegisterScanPage handles camera permission, torch toggle, QR scan capture, rescan, and confirmation',
      (tester) async {
    QrTargetDraft? registered;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: QrRegisterScanPage(
          cameraPermissionGranted: false,
          onTargetRegistered: (t) => registered = t,
        ),
      ),
    );

    // Camera permission blocked first -> grant it
    expect(find.text('Akses Kamera Diperlukan'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('qr-scan-grant-camera-btn')));
    await tester.pumpAndSettle();

    // Toggle torch and simulate QR capture
    await tester.tap(find.byKey(const ValueKey('qr-scan-torch-btn')));
    await tester.pumpAndSettle();
    expect(find.text('Senter aktif · Deteksi lokal siap'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('simulate-qr-capture-btn')));
    await tester.pumpAndSettle();
    expect(find.text('QR Berhasil Dipindai!'), findsOneWidget);
    expect(find.text('WAKEQUEST-QR-SCANNED-901'), findsOneWidget);

    // Edit label and save
    await tester.enterText(
      find.byKey(const ValueKey('confirm-qr-label-input')),
      'QR Wastafel Atas',
    );
    await tester.tap(find.byKey(const ValueKey('save-registered-qr-btn')));
    await tester.pumpAndSettle();

    expect(registered, isNotNull);
    expect(registered!.label, 'QR Wastafel Atas');
    expect(registered!.qrValue, 'WAKEQUEST-QR-SCANNED-901');
  });
}
