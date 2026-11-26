import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/core/repositories/alarm_repository.dart';
import 'package:wakequest/core/repositories/permission_repository.dart';
import 'package:wakequest/main.dart';

void main() {
  testWidgets(
      'PermissionBanner displays missing exact alarm warning and hides after granting all',
      (WidgetTester tester) async {
    final alarmRepo = MockAlarmRepository();
    final permRepo = MockPermissionRepository();

    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: alarmRepo,
        permissionRepository: permRepo,
      ),
    );

    expect(find.byKey(const Key('permission-banner')), findsOneWidget);
    expect(find.textContaining('Exact Alarm belum aktif'), findsOneWidget);

    await tester.tap(find.byKey(const Key('open-permission-sheet-button')));
    await tester.pumpAndSettle();

    expect(find.text('Izin Keandalan Alarm Android'), findsOneWidget);
    final grantAllBtn = find.byKey(const Key('grant-all-permissions-button'));
    await tester.ensureVisible(grantAllBtn);
    await tester.tap(grantAllBtn);
    await tester.pumpAndSettle();

    expect(permRepo.allGranted, isTrue);
    expect(find.byKey(const Key('permission-banner')), findsNothing);
  });

  testWidgets('PermissionBanner can be temporarily dismissed and empty state shows quick CTA',
      (WidgetTester tester) async {
    final emptyRepo = MockAlarmRepository(initialAlarms: const []);
    final permRepo = MockPermissionRepository();

    await tester.pumpWidget(
      WakeQuestApp(
        alarmRepository: emptyRepo,
        permissionRepository: permRepo,
      ),
    );

    expect(find.byKey(const Key('permission-banner')), findsOneWidget);
    await tester.tap(find.byKey(const Key('dismiss-permission-banner')));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -420));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('permission-banner')), findsNothing);
    expect(find.byKey(const Key('empty-create-alarm-button')), findsOneWidget);
    expect(find.byKey(const Key('empty-quick-alarm-button')), findsOneWidget);
  });
}
