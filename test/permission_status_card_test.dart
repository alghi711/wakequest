import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/features/settings/presentation/widgets/permission_status_card.dart';

void main() {
  testWidgets(
      'PermissionStatusCard displays all 4 Android permission tiles, toggles status, and triggers refresh',
      (tester) async {
    final repo = MockPermissionRepository();
    var refreshCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: PermissionStatusCard(
              repository: repo,
              onRefresh: () => refreshCount++,
            ),
          ),
        ),
      ),
    );

    expect(find.text('1 dari 4 Izin Terpenuhi'), findsOneWidget);
    expect(find.byKey(const ValueKey('perm-status-tile-exactAlarm')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('perm-status-tile-notifications')),
      findsOneWidget,
    );

    // Grant exactAlarm individually
    await tester.tap(find.byKey(const ValueKey('settings-perm-btn-exactAlarm')));
    await tester.pumpAndSettle();
    expect(repo.isGranted(AppPermissionType.exactAlarm), isTrue);
    expect(find.text('2 dari 4 Izin Terpenuhi'), findsOneWidget);

    // Trigger refresh button
    await tester.tap(find.byKey(const ValueKey('perm-card-refresh-btn')));
    await tester.pumpAndSettle();
    expect(refreshCount, 1);

    // Grant all remaining
    await tester.tap(
      find.byKey(const ValueKey('settings-grant-all-permissions-btn')),
    );
    await tester.pumpAndSettle();
    expect(find.text('4 dari 4 Izin Terpenuhi'), findsOneWidget);
  });
}
