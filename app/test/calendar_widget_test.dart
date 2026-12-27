import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:table_calendar/table_calendar.dart';
import '../lib/data/models.dart';
import '../lib/data/repo/task_repo.dart';
import '../lib/ui/calendar/month_grid.dart';
import '../lib/ui/calendar/week_view.dart';
import '../lib/ui/calendar/day_agenda.dart';

void main() {
  group('Calendar UI', () {
    testWidgets('MonthGrid builds without errors', (tester) async {
      final repo = _FakeTaskRepo();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MonthGrid(
              taskRepo: repo,
              userId: 'test_user',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify that the calendar grid is rendered
      expect(find.text('2020'), findsWidgets);
      expect(find.byType(TableCalendar), findsWidgets);
    });

    testWidgets('WeekView builds without errors', (tester) async {
      final repo = _FakeTaskRepo();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WeekView(
              taskRepo: repo,
              userId: 'test_user',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No tasks for this day'), findsWidgets);
    });

    testWidgets('DayAgenda shows empty state when no tasks', (tester) async {
      final repo = _FakeTaskRepo();
      final today = DateTime.now();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DayAgenda(
              taskRepo: repo,
              userId: 'test_user',
              day: today,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No tasks scheduled for this day'), findsWidgets);
    });
  });
}

class _FakeTaskRepo extends TaskRepo {
  _FakeTaskRepo();

  @override
  Future<List<TaskModel>> all({bool completed = false}) async {
    return [];
  }

  @override
  Future<List<TaskModel>> withDueOn(DateTime day) async {
    return [];
  }

  @override
  Future<TaskModel> reschedule(String id, DateTime day) async {
    throw UnimplementedError();
  }
}