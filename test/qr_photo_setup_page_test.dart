import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/alarm_challenge.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';
import 'package:wakequest/features/qr_photo/presentation/qr_photo_setup_page.dart';

void main() {
  testWidgets(
      'QrPhotoSetupPage switches QR & Photo tabs, picks target, selects fallback, and saves',
      (tester) async {
    QrPhotoSetupResult? savedResult;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: QrPhotoSetupPage(
          onSaved: (res) => savedResult = res,
        ),
      ),
    );

    expect(find.text('Tantangan QR & Foto'), findsOneWidget);
    expect(find.text('Belum Ada QR Terdaftar'), findsOneWidget);

    final scrollable = find.byType(Scrollable).first;

    // Select a quick QR preset
    final presetFinder = find.byKey(const ValueKey('qr-preset-1'));
    await tester.ensureVisible(presetFinder);
    await tester.pumpAndSettle();
    await tester.tap(presetFinder);
    await tester.pumpAndSettle();
    expect(find.text('QR Kamar Mandi'), findsWidgets);

    // Scroll back up to switch to Photo tab and pick Toothbrush
    final photoTab = find.byKey(const ValueKey('tab-photo-challenge'));
    await tester.scrollUntilVisible(photoTab, -200, scrollable: scrollable);
    await tester.ensureVisible(photoTab);
    await tester.pumpAndSettle();
    await tester.tap(photoTab);
    await tester.pumpAndSettle();

    final toothbrushFinder = find.byKey(const ValueKey('photo-option-toothbrush'));
    await tester.ensureVisible(toothbrushFinder);
    await tester.pumpAndSettle();
    await tester.tap(toothbrushFinder);
    await tester.pumpAndSettle();
    expect(find.text('Target: Sikat Gigi'), findsOneWidget);

    // Pick Typing fallback
    final typingFallback = find.byKey(const ValueKey('fallback-choice-TYPING'));
    await tester.scrollUntilVisible(typingFallback, 200, scrollable: scrollable);
    await tester.ensureVisible(typingFallback);
    await tester.pumpAndSettle();
    await tester.tap(typingFallback);
    await tester.pumpAndSettle();

    // Save
    await tester.tap(find.byKey(const ValueKey('qr-photo-save-btn')));
    await tester.pumpAndSettle();

    expect(savedResult, isNotNull);
    expect(savedResult!.activeTab, QrPhotoTab.photo);
    expect(savedResult!.qrTarget?.qrValue, 'WAKEQUEST-QR-BATHROOM-01');
    expect(savedResult!.photoTarget.targetLabel, 'toothbrush');
    expect(savedResult!.fallbackType, ChallengeType.typing);
  });
}
