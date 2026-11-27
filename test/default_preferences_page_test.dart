import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/app_settings.dart';
import 'package:wakequest/features/settings/presentation/default_preferences_page.dart';

void main() {
  testWidgets(
      'DefaultPreferencesPage edits snooze, volume, presets, reset, and saves',
      (tester) async {
    AppSettings? saved;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DefaultPreferencesPage(
          initialSettings: AppSettings.defaults(),
          onSaved: (value) => saved = value,
        ),
      ),
    );

    expect(find.text('Preferensi Bawaan'), findsOneWidget);
    expect(find.text('5 mnt · maks 3×'), findsOneWidget);
    expect(find.text('Maks 80%'), findsOneWidget);
    expect(find.text('Gentle Wake ON'), findsOneWidget);

    // Increment snooze duration via stepper (5 -> 6)
    final incBtn = find.byKey(const ValueKey('default-prefs-snooze-inc'));
    await tester.scrollUntilVisible(
      incBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(incBtn);
    await tester.pumpAndSettle();
    await tester.tap(incBtn);
    await tester.pumpAndSettle();
    expect(find.text('6 menit'), findsOneWidget);

    // Apply "Disiplin" preset (90%, no snooze, gentle wake OFF)
    final strictPreset =
        find.byKey(const ValueKey('default-prefs-preset-strict'));
    await tester.scrollUntilVisible(
      strictPreset,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(strictPreset);
    await tester.pumpAndSettle();
    await tester.tap(strictPreset);
    await tester.pumpAndSettle();

    // Save preferences
    await tester.tap(find.byKey(const ValueKey('default-prefs-save-btn')));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.safeVolumeLimit, 90);
    expect(saved!.maxSnoozeCount, 0);
    expect(saved!.defaultSnoozeMinutes, 3);
    expect(saved!.gentleWakeEnabled, isFalse);

    // Reset button restores defaults (5m, 3x, 80%, gentleWake=true)
    await tester.tap(find.byKey(const ValueKey('default-prefs-reset-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('default-prefs-save-btn')));
    await tester.pumpAndSettle();

    expect(saved!.safeVolumeLimit, 80);
    expect(saved!.maxSnoozeCount, 3);
    expect(saved!.defaultSnoozeMinutes, 5);
    expect(saved!.gentleWakeEnabled, isTrue);
  });
}
