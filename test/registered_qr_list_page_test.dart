import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';
import 'package:wakequest/features/qr_photo/presentation/registered_qr_list_page.dart';

void main() {
  testWidgets(
      'RegisteredQrListPage renders mock QR codes, adds new QR, deletes with undo, and selects target',
      (tester) async {
    QrTargetDraft? picked;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: RegisteredQrListPage(
          onSelected: (target) => picked = target,
        ),
      ),
    );

    expect(find.text('Daftar QR Terdaftar'), findsOneWidget);
    expect(find.text('QR Kamar Mandi'), findsOneWidget);
    expect(find.text('QR Meja Kerja'), findsOneWidget);

    // Add a new custom QR
    await tester.tap(find.byKey(const ValueKey('add-qr-fab')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('new-qr-label-field')),
      'QR Pintu Balkon',
    );
    await tester.tap(find.byKey(const ValueKey('confirm-new-qr-btn')));
    await tester.pumpAndSettle();
    expect(find.text('QR Pintu Balkon'), findsOneWidget);

    // Delete QR Kamar Mandi and undo it
    await tester.tap(find.byKey(const ValueKey('delete-qr-1')));
    await tester.pumpAndSettle();
    expect(find.text('QR Kamar Mandi'), findsNothing);
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(find.text('QR Kamar Mandi'), findsOneWidget);

    // Select QR Meja Kerja
    final selectDesk = find.byKey(const ValueKey('select-qr-2'));
    await tester.ensureVisible(selectDesk);
    await tester.pumpAndSettle();
    await tester.tap(selectDesk);
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!.label, 'QR Meja Kerja');
  });
}
