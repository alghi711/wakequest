import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/settings/presentation/widgets/theme_picker_card.dart';

void main() {
  testWidgets(
      'ThemePickerCard switches between LIGHT, DARK, and SYSTEM with live preview',
      (tester) async {
    var mode = 'LIGHT';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ThemePickerCard(
                  selectedMode: mode,
                  onModeChanged: (next) => setState(() => mode = next),
                ),
              ),
            );
          },
        ),
      ),
    );

    expect(find.text('Terang'), findsWidgets);
    expect(find.text('MODE TERANG'), findsOneWidget);

    // Switch to DARK
    await tester.tap(find.byKey(const ValueKey('theme-option-DARK')));
    await tester.pumpAndSettle();
    expect(mode, 'DARK');
    expect(find.text('MODE GELAP'), findsOneWidget);

    final previewBox = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('theme-live-preview-surface')),
    );
    final decoration = previewBox.decoration! as BoxDecoration;
    expect(decoration.color, ThemePickerCard.darkCanvas);

    // Switch to SYSTEM
    await tester.tap(find.byKey(const ValueKey('theme-option-SYSTEM')));
    await tester.pumpAndSettle();
    expect(mode, 'SYSTEM');
    expect(find.text('Ikuti Sistem'), findsOneWidget);

    expect(AppTheme.resolveThemeMode('DARK'), ThemeMode.dark);
    expect(AppTheme.resolveThemeMode('SYSTEM'), ThemeMode.system);
    expect(AppTheme.resolveThemeMode('LIGHT'), ThemeMode.light);
  });
}
