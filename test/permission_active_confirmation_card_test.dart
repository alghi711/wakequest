import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/features/settings/presentation/widgets/permission_active_confirmation_card.dart';

void main() {
  testWidgets(
      'PermissionActiveConfirmationCard transitions from pending to confirmed and triggers follow-up actions',
      (tester) async {
    final repo = MockPermissionRepository();
    var testAlarmCalled = 0;
    var guideCalled = 0;
    var recheckCalled = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: PermissionActiveConfirmationCard(
              repository: repo,
              onTestAlarmSimulation: () => testAlarmCalled++,
              onOpenGuide: () => guideCalled++,
              onRecheckStatus: () => recheckCalled++,
            ),
          ),
        ),
      ),
    );

    // Initially only notifications granted -> pending state with continue guide CTA
    expect(find.text('1 Aktif · 3 Belum Aktif'), findsOneWidget);
    await tester
        .tap(find.byKey(const ValueKey('perm-confirm-continue-guide-btn')));
    await tester.pumpAndSettle();
    expect(guideCalled, 1);

    // Re-check status stamps verification badge
    await tester.tap(find.byKey(const ValueKey('perm-confirm-recheck-btn')));
    await tester.pumpAndSettle();
    expect(recheckCalled, 1);
    expect(
      find.byKey(const ValueKey('perm-confirm-verified-stamp')),
      findsOneWidget,
    );

    // Grant all permissions -> switches to full active confirmation + test alarm CTA
    repo.grantAll();
    await tester.pumpAndSettle();

    expect(find.text('Semua Izin Alarm Terkonfirmasi Aktif'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('perm-confirm-test-alarm-btn')));
    await tester.pumpAndSettle();
    expect(testAlarmCalled, 1);

    await tester
        .tap(find.byKey(const ValueKey('perm-confirm-review-guide-btn')));
    await tester.pumpAndSettle();
    expect(guideCalled, 2);
  });
}
