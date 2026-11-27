import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/features/settings/presentation/widgets/critical_permission_denied_banner.dart';

void main() {
  testWidgets(
      'CriticalPermissionDeniedBanner displays denied critical impacts and disappears once all critical granted',
      (tester) async {
    final repo = MockPermissionRepository();
    var guideOpened = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: CriticalPermissionDeniedBanner(
              repository: repo,
              onOpenGuide: () => guideOpened = true,
            ),
          ),
        ),
      ),
    );

    // Mock default has exactAlarm & fullScreenIntent denied (2 critical)
    expect(
      find.byKey(const ValueKey('critical-permission-denied-banner')),
      findsOneWidget,
    );
    expect(find.text('2 Izin Penting Ditolak'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('critical-banner-guide-btn')));
    await tester.pumpAndSettle();
    expect(guideOpened, isTrue);

    // Fix first missing (Exact Alarm) -> drops to 1 missing
    await tester.tap(find.byKey(const ValueKey('critical-banner-fix-btn')));
    await tester.pumpAndSettle();
    expect(find.text('1 Izin Penting Ditolak'), findsOneWidget);

    // Fix second missing (Full-Screen) -> banner disappears!
    await tester.tap(find.byKey(const ValueKey('critical-banner-fix-btn')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('critical-permission-denied-banner')),
      findsNothing,
    );
  });
}
