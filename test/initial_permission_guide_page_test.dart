import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/features/settings/presentation/initial_permission_guide_page.dart';

void main() {
  testWidgets(
      'InitialPermissionGuidePage walks through welcome -> permissions grant -> ready summary',
      (tester) async {
    bool? completedAllCritical;
    final repo = MockPermissionRepository();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: InitialPermissionGuidePage(
          permissionRepository: repo,
          onCompleted: (ok) => completedAllCritical = ok,
        ),
      ),
    );

    expect(find.text('Bangun Tepat Waktu, 100% Offline'), findsOneWidget);

    // Step 1 -> Step 2
    await tester.tap(find.byKey(const ValueKey('onboarding-next-btn')));
    await tester.pumpAndSettle();
    expect(find.text('Status Izin (1/4)'), findsOneWidget);

    // Grant all permissions
    await tester.tap(find.byKey(const ValueKey('onboarding-grant-all-btn')));
    await tester.pumpAndSettle();
    expect(find.text('Status Izin (4/4)'), findsOneWidget);

    // Step 2 -> Step 3 summary
    await tester.tap(find.byKey(const ValueKey('onboarding-next-btn')));
    await tester.pumpAndSettle();
    expect(find.text('Semua Izin Kritis Aktif!'), findsOneWidget);

    // Finish onboarding
    await tester.tap(find.byKey(const ValueKey('onboarding-next-btn')));
    await tester.pumpAndSettle();
    expect(completedAllCritical, isTrue);
  });
}
