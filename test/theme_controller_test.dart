import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wakequest/core/database/wakequest_database.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/core/services/preferences_service.dart';
import 'package:wakequest/core/services/theme_controller.dart';
import 'package:wakequest/main.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('ThemeController loads, persists, and restores theme mode from SQLite',
      () async {
    final tmpDir = await Directory.systemTemp.createTemp('wq_theme_ctrl_');
    addTearDown(() async {
      if (await tmpDir.exists()) {
        await tmpDir.delete(recursive: true);
      }
    });

    final dbPath = '${tmpDir.path}/theme.db';
    final db = WakeQuestDatabase(customPath: dbPath);
    final prefs = PreferencesService(database: db);
    final controller = ThemeController(preferencesService: prefs);

    var changes = 0;
    controller.addListener(() => changes++);

    expect(await controller.initialize(), ThemeMode.light);
    expect(controller.isDarkEffective(Brightness.dark), isFalse);

    await controller.setThemeMode('DARK');
    expect(controller.themeMode, ThemeMode.dark);
    expect(controller.isDarkEffective(Brightness.light), isTrue);
    expect(changes, 1);

    await controller.cycleThemeMode();
    expect(controller.themeMode, ThemeMode.system);
    expect(controller.isDarkEffective(Brightness.dark), isTrue);
    expect(controller.isDarkEffective(Brightness.light), isFalse);

    // Reopen fresh controller from same SQLite database
    final reloadedPrefs = PreferencesService(database: db);
    final reloadedController =
        ThemeController(preferencesService: reloadedPrefs);
    expect(await reloadedController.initialize(), ThemeMode.system);

    await reloadedController.setFlutterThemeMode(ThemeMode.dark);
    expect(reloadedController.rawThemeMode, 'DARK');

    controller.dispose();
    reloadedController.dispose();
    await db.close();
  });

  testWidgets(
      'WakeQuestApp reacts live to ThemeController theme changes',
      (tester) async {
    final prefs = PreferencesService();
    final themeController = ThemeController(preferencesService: prefs);

    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: MockAlarmRepository(),
        permissionRepository: MockPermissionRepository(),
        preferencesService: prefs,
        themeController: themeController,
      ),
    );

    MaterialApp appWidget() => tester.widget<MaterialApp>(find.byType(MaterialApp));

    expect(appWidget().themeMode, ThemeMode.light);

    await themeController.setThemeMode('DARK');
    await tester.pumpAndSettle();
    expect(appWidget().themeMode, ThemeMode.dark);

    await themeController.setThemeMode('SYSTEM');
    await tester.pumpAndSettle();
    expect(appWidget().themeMode, ThemeMode.system);

    await tester.pumpWidget(const SizedBox.shrink());
    themeController.dispose();
    prefs.dispose();
  });
}
