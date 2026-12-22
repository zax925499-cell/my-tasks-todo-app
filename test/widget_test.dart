import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:todo_app/main.dart';

class _InMemoryStorage extends TaskStorage {
  List<TodoItem>? savedTasks;
  bool? savedDarkMode;

  @override
  Future<List<TodoItem>?> loadTasks() async => savedTasks;

  @override
  Future<void> saveTasks(List<TodoItem> tasks) async {
    savedTasks = List<TodoItem>.from(tasks);
  }

  @override
  Future<bool?> loadDarkMode() async => savedDarkMode;

  @override
  Future<void> saveDarkMode(bool isDark) async {
    savedDarkMode = isDark;
  }
}

void main() {
  testWidgets('Loads starter tasks, adds new task, filters, and toggles theme',
      (WidgetTester tester) async {
    final storage = _InMemoryStorage();
    await tester.pumpWidget(TodoApp(storage: storage));
    await tester.pumpAndSettle();

    expect(find.text('My Tasks'), findsOneWidget);
    expect(find.text('Welcome to My Tasks'), findsOneWidget);
    expect(find.text('1 of 4 completed'), findsOneWidget);

    // Add a new task via the FAB bottom sheet.
    await tester.tap(find.text('New Task'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Task title'),
      'Finish APK build',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Notes (optional)'),
      'Verify and share with user',
    );
    await tester.tap(find.text('Add Task'));
    await tester.pumpAndSettle();

    expect(find.text('Finish APK build'), findsOneWidget);
    expect(find.text('1 of 5 completed'), findsOneWidget);
    expect(storage.savedTasks?.length, 5);

    // Filter to Done only.
    await tester.tap(find.text('Done (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Drink 8 glasses of water'), findsOneWidget);
    expect(find.text('Finish APK build'), findsNothing);

    // Toggle dark mode.
    await tester.tap(find.byTooltip('Dark mode'));
    await tester.pumpAndSettle();
    expect(storage.savedDarkMode, isTrue);
  });
}
