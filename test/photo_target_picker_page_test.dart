import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/qr_photo/models/qr_photo_config.dart';
import 'package:wakequest/features/qr_photo/presentation/photo_target_picker_page.dart';

void main() {
  testWidgets(
      'PhotoTargetPickerPage filters catalog by category/search, selects object, and confirms target',
      (tester) async {
    PhotoTargetDraft? picked;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PhotoTargetPickerPage(
          onPicked: (target) => picked = target,
        ),
      ),
    );

    expect(find.text('Pilih Objek Target Foto'), findsOneWidget);
    expect(find.byKey(const ValueKey('photo-grid-item-cup')), findsOneWidget);

    // Search for "Sepatu"
    await tester.enterText(
      find.byKey(const ValueKey('photo-target-search-input')),
      'Sepatu',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('photo-grid-item-shoe')), findsOneWidget);
    expect(find.byKey(const ValueKey('photo-grid-item-cup')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('photo-grid-item-shoe')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('confirm-photo-target-btn')));
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!.targetLabel, 'shoe');
    expect(picked!.displayName, 'Sepatu Lari');
  });
}
