import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../data/models.dart';
import '../../data/repo/task_repo.dart';
import '../../core/colors.dart';

/// A month-grid calendar view that displays tasks as colored dots/chips on each day.
/// Supports drag-and-drop rescheduling via DragTarget.
class MonthGrid extends StatefulWidget {
  final TaskRepo taskRepo;
  final String userId;
  final List<ListModel>? lists;
  final ValueChanged<DateTime>? onDaySelected;
  final ValueChanged<Map<String, dynamic>>? onTaskRescheduled;

  const MonthGrid({
    super.key,
    required this.taskRepo,
    required this.userId,
    this.lists,
    this.onDaySelected,
    this.onTaskRescheduled,
  });

  @override
  State<MonthGrid> createState() => _MonthGridState();
}

class _MonthGridState extends State<MonthGrid> {
  late DateTime _focusedDay;
  late DateTime _selectedDay;
  final Set<DateTime> _daysWithTasks = {};
  final Map<DateTime, List<Map<String, dynamic>>> _tasksByDay = {};
  bool _rescheduling = false;

  @override
  void initState() {
    super.initState();
    _focusedDay = DateTime.now();
    _selectedDay = DateTime.now();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    final allTasks = await widget.taskRepo.all();
    for (final task in allTasks) {
      if (task.due != null) {
        final day = DateTime(task.due!.year, task.due!.month, task.due!.day);
        _daysWithTasks.add(day);
        _tasksByDay.putIfAbsent(day, () => []).add({
          'id': task.id,
          'title': task.title,
          'listId': task.listId,
          'due': task.due,
        });
      }
    }
    setState(() {});
  }

  /// Gets the list color for a given list ID.
  Color _getColorForList(String? listId) {
    if (listId == null || widget.lists == null) {
      return paletteColor(0);
    }
    final index = widget.lists!.indexWhere((l) => l.id == listId);
    return paletteColor(index >= 0 ? index : 0);
  }

  /// Reschedules a task to [day] via [TaskRepo.reschedule] and refreshes.
  Future<void> _reschedule(Map<String, dynamic> task, DateTime day) async {
    final from = task['due'] as DateTime?;
    if (from != null &&
        from.year == day.year &&
        from.month == day.month &&
        from.day == day.day) {
      return;
    }
    setState(() => _rescheduling = true);
    try {
      await widget.taskRepo.reschedule(task['id'] as String, day);
      widget.onTaskRescheduled?.call({
        'id': task['id'],
        'from': from,
        'to': day,
      });
      await _loadTasks();
    } finally {
      if (mounted) setState(() => _rescheduling = false);
    }
  }

  /// Builds a draggable task chip used inside day cells.
  Widget _buildTaskChip(Map<String, dynamic> task) {
    final color = _getColorForList(task['listId'] as String?);
    final title = task['title'] as String;
    final due = task['due'] as DateTime?;
    final dueLabel =
        due == null ? '' : ': ${DateFormat('MMM d').format(due)}';
    final semanticsLabel = 'Task $title due$dueLabel. '
        'Drag to another day to reschedule.';
    return Draggable<Map<String, dynamic>>(
      data: task,
      feedback: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 8,
            ),
          ],
        ),
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      childWhenDragging: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Semantics(
        label: semanticsLabel,
        child: Chip(
          label: Text(
            title.split(' ').take(2).join(' '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          backgroundColor: color.withValues(alpha: 0.15),
          labelStyle: TextStyle(color: color, fontSize: 10),
          padding: const EdgeInsets.symmetric(horizontal: 2),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          side: BorderSide(color: color),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return TableCalendar<DateTime>(
      firstDay: DateTime.utc(2020, 1, 1),
      lastDay: DateTime.utc(2030, 12, 31),
      focusedDay: _focusedDay,
      selectedDayPredicate: (day) => isSameDay(day, _selectedDay),
      onDaySelected: (selectedDay, focusedDay) {
        setState(() {
          _selectedDay = selectedDay;
          _focusedDay = focusedDay;
        });
        widget.onDaySelected?.call(selectedDay);
      },
      onPageChanged: (focusedDay) {
        _focusedDay = focusedDay;
        _loadTasks();
      },
      availableGestures: AvailableGestures.all,
      daysOfWeekVisible: true,
      headerVisible: true,
      startingDayOfWeek: StartingDayOfWeek.sunday,
      weekendDays: const [DateTime.saturday, DateTime.sunday],
      daysOfWeekHeight: 24,
      rowHeight: 60,
      calendarBuilders: CalendarBuilders<DateTime>(
        dowBuilder: (context, date) {
          final dayName = ['M', 'T', 'W', 'T', 'F', 'S', 'S'][date.weekday - 1];
          return Container(
            alignment: Alignment.center,
            child: Text(
              dayName,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        },
        defaultBuilder: (context, date, focused) {
          final tasks = _tasksByDay[date] ?? [];
          final isToday = isSameDay(date, DateTime.now());
          final daySemantics = 'Day ${date.day}, '
              '${DateFormat('MMM yyyy').format(date)}'
              '${tasks.isNotEmpty ? ' with ${tasks.length} task'
                  '${tasks.length > 1 ? 's' : ''}' : ''}'
              '${isToday ? ', today' : ''}. '
              'Drop a task chip on this day to reschedule it there.';

          return DragTarget<Map<String, dynamic>>(
            onWillAccept: (_) => true,
            onAccept: (task) {
              _reschedule(task, date);
            },
            builder: (context, candidates, _) {
              final isCandidate =
                  candidates.isNotEmpty && candidates.first != null;
              return Focus(
                child: Container(
                  margin: const EdgeInsets.symmetric(
                      horizontal: 2, vertical: 4),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isToday
                        ? Theme.of(context).colorScheme.primaryContainer
                        : null,
                    border: Border.all(
                      color: isCandidate
                          ? Theme.of(context).colorScheme.primary
                          : Colors.transparent,
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Semantics(
                    label: daySemantics,
                    container: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          date.day.toString(),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isToday
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: isToday
                                ? Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer
                                : null,
                          ),
                        ),
                        if (tasks.isNotEmpty)
                          Expanded(
                            child: Wrap(
                              spacing: 2,
                              runSpacing: 2,
                              alignment: WrapAlignment.start,
                              children: tasks
                                  .take(3)
                                  .map(_buildTaskChip)
                                  .toList(),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
        outsideBuilder: (context, date, focused) {
          return Container(
            margin:
                const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Opacity(
              opacity: 0.4,
              child: Text(
                date.day.toString(),
                style: const TextStyle(fontSize: 14),
              ),
            ),
          );
        },
      ),
    );
  }
}