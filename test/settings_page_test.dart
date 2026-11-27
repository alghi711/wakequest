import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/models/app_settings.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/features/settings/presentation/settings_page.dart';

void main() {
  testWidgets(
      'SettingsPage updates mock default settings and grants Android permissions interactively',
      (tester) async {
    AppSettings? latestSettings;
    final permRepo = MockPermissionRepository();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: SettingsPage(
          permissionRepository: permRepo,
          onSettingsChanged: (s) => latestSettings = s,
        ),
      ),
    );

    expect(find.text('Pengaturan & Izin'), findsOneWidget);
    expect(find.text('1 dari 4 Izin Aktif'), findsOneWidget);

    // Change default snooze minutes to 10
    final snooze10 = find.byKey(const ValueKey('settings-snooze-min-10'));
    await tester.scrollUntilVisible(
      snooze10,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(snooze10);
    await tester.pumpAndSettle();
    await tester.tap(snooze10);
    await tester.pumpAndSettle();
    expect(latestSettings?.defaultSnoozeMinutes, 10);

    // Grant all permissions
    final grantAllBtn = find.byKey(
      const ValueKey('settings-grant-all-permissions-btn'),
    );
    await tester.scrollUntilVisible(
      grantAllBtn,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(grantAllBtn);
    await tester.pumpAndSettle();
    await tester.tap(grantAllBtn);
    await tester.pumpAndSettle();

    expect(permRepo.allGranted, isTrue);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('settings-permission-count')),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('4 dari 4 Izin Aktif'), findsOneWidget);
  });
}
