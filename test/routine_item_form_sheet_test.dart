import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';
import 'package:wakequest/features/routine_stats/presentation/widgets/routine_item_form_sheet.dart';

void main() {
  testWidgets(
      'RoutineItemFormSheet validates empty title, creates new activity, and edits/deletes existing activity',
      (tester) async {
    RoutineItemFormResult? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: RoutineItemFormSheet(
            nextOrderIndex: 5,
            onSubmitted: (r) => result = r,
          ),
        ),
      ),
    );

    // Submitting empty title shows validation error
    final saveBtn = find.byKey(const ValueKey('routine-form-save-btn'));
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();
    expect(find.text('Nama aktivitas pagi tidak boleh kosong.'), findsOneWidget);
    expect(result, isNull);

    // Fill title, pick 10 min duration, and save
    await tester.enterText(
      find.byKey(const ValueKey('routine-form-title-input')),
      'Meditasi Pagi',
    );
    final dur10 = find.byKey(const ValueKey('routine-duration-10'));
    await tester.ensureVisible(dur10);
    await tester.tap(dur10);
    await tester.pumpAndSettle();

    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.action, RoutineFormAction.saved);
    expect(result!.item.title, 'Meditasi Pagi');
    expect(result!.item.durationMin, 10);

    // Now test edit mode delete action
    RoutineItemFormResult? deleteResult;
    const existing = RoutineChecklistItem(
      id: 7,
      title: 'Sarapan',
      orderIndex: 2,
      durationMin: 15,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: RoutineItemFormSheet(
            initialItem: existing,
            onSubmitted: (r) => deleteResult = r,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('routine-form-delete-btn')));
    await tester.pumpAndSettle();
    expect(deleteResult?.action, RoutineFormAction.deleted);
    expect(deleteResult?.item.id, 7);
  });
}
