import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakequest/app/theme/app_theme.dart';
import 'package:wakequest/features/routine_stats/models/routine_stats_models.dart';
import 'package:wakequest/features/routine_stats/presentation/widgets/routine_checklist_widget.dart';

class _ChecklistHost extends StatefulWidget {
  const _ChecklistHost();

  @override
  State<_ChecklistHost> createState() => _ChecklistHostState();
}

class _ChecklistHostState extends State<_ChecklistHost> {
  List<RoutineChecklistItem> _items = RoutineChecklistItem.mockDefaults();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: RoutineChecklistWidget(
          items: _items,
          onToggleComplete: (id) {
            setState(() {
              _items = _items
                  .map((i) => i.id == id
                      ? i.copyWith(isCompleted: !i.isCompleted, isSkipped: false)
                      : i)
                  .toList();
            });
          },
          onToggleSkip: (id) {
            setState(() {
              _items = _items
                  .map((i) => i.id == id
                      ? i.copyWith(isSkipped: !i.isSkipped, isCompleted: false)
                      : i)
                  .toList();
            });
          },
          onResetAll: () {
            setState(() {
              _items = _items
                  .map((i) => i.copyWith(isCompleted: false, isSkipped: false))
                  .toList();
            });
          },
        ),
      ),
    );
  }
}

void main() {
  testWidgets(
      'RoutineChecklistWidget supports filtering, skipping, completing, and resetting checklist',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const _ChecklistHost(),
      ),
    );

    expect(find.text('2 dari 5 Selesai'), findsOneWidget);

    // Filter to Pending -> hides already completed items 1 & 2
    await tester.tap(find.byKey(const ValueKey('routine-filter-pending')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('routine-item-1')), findsNothing);
    expect(find.byKey(const ValueKey('routine-item-3')), findsOneWidget);

    // Skip item 3
    await tester.tap(find.byKey(const ValueKey('routine-skip-3')));
    await tester.pumpAndSettle();
    expect(find.text('1 dilewati'), findsOneWidget);

    // Reset all -> back to 0 dari 5 Selesai
    await tester.tap(find.byKey(const ValueKey('routine-reset-all-btn')));
    await tester.pumpAndSettle();
    expect(find.text('0 dari 5 Selesai'), findsOneWidget);
  });
}
