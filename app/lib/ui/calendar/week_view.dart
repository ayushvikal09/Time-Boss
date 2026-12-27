import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../data/models.dart';
import '../../data/repo/task_repo.dart';
import '../../core/colors.dart';

/// A week-agenda view showing tasks lined up by time-of-day across 7 days.
class WeekView extends StatefulWidget {
  final TaskRepo taskRepo;
  final String userId;
  final List<ListModel>? lists;
  final ValueChanged<Map<String, dynamic>>? onTaskRescheduled;

  const WeekView({
    super.key,
    required this.taskRepo,
    required this.userId,
    this.lists,
    this.onTaskRescheduled,
  });

  @override
  State<WeekView> createState() => _WeekViewState();
}

class _WeekViewState extends State<WeekView> {
  DateTime? _selectedDay;
  final Set<DateTime> _daysWithTasks = {};
  final Map<DateTime, List<Map<String, dynamic>>> _tasksByDay = {};

  @override
  void initState() {
    super.initState();
    _selectedDay = DateTime.now();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    final allTasks = await widget.taskRepo.all();
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));

    for (final task in allTasks) {
      if (task.due != null) {
        final due = task.due!;
        final day = DateTime(due.year, due.month, due.day);
        // Include days within the current week
        if (day.isAfter(monday.subtract(const Duration(days: 1))) &&
            day.isBefore(sunday.add(const Duration(days: 1)))) {
          _daysWithTasks.add(day);
          _tasksByDay.putIfAbsent(day, () => []).add({
            'id': task.id,
            'title': task.title,
            'listId': task.listId,
            'hour': due.hour,
            'minute': due.minute,
            'due': task.due,
          });
        }
      }
    }
    setState(() {});
  }

  Color _getColorForList(String? listId) {
    if (listId == null || widget.lists == null) {
      return paletteColor(0);
    }
    final index = widget.lists!.indexWhere((l) => l.id == listId);
    return paletteColor(index >= 0 ? index : 0);
  }

  Widget _buildTaskTile(Map<String, dynamic> task) {
    final color = _getColorForList(task['listId'] as String?);
    final hour = task['hour'] as int;
    final minute = task['minute'] as int;

    return ListTile(
      leading: Container(
        width: 4,
        height: 32,
        color: color,
      ),
      title: Text(
        task['title'] as String,
        style: const TextStyle(fontSize: 14),
      ),
      subtitle: Text(
        '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
        style: const TextStyle(fontSize: 12, color: Colors.grey),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Week header calendar (horizontal scroll)
        SizedBox(
          height: 80,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: 7,
            itemBuilder: (context, index) {
              final day = DateTime.now()
                  .add(Duration(days: index - DateTime.now().weekday + 1));
              return _buildDayHeader(day);
            },
          ),
        ),
        const Divider(height: 1),
        // Expanded task list area
        Expanded(
          child: _buildTaskList(),
        ),
      ],
    );
  }

  Widget _buildDayHeader(DateTime day) {
    final isToday = isSameDay(day, DateTime.now());
    final hasTasks =
        _daysWithTasks.contains(DateTime(day.year, day.month, day.day));

    return Container(
      width: 80,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: hasTasks
                ? Theme.of(context).colorScheme.primary
                : Colors.transparent,
            width: 2,
          ),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _weekdayShort[day.weekday - 1],
            style: const TextStyle(fontSize: 10, color: Colors.grey),
          ),
          Text(
            '${day.day}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
              color: isToday
                  ? Theme.of(context).colorScheme.primary
                  : Colors.black87,
            ),
          ),
          const SizedBox(height: 2),
          Container(
            width: 16,
            height: 4,
            decoration: BoxDecoration(
              color: hasTasks
                  ? Theme.of(context).colorScheme.primary
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskList() {
    final today = DateTime(
      _selectedDay?.year ?? DateTime.now().year,
      _selectedDay?.month ?? DateTime.now().month,
      _selectedDay?.day ?? DateTime.now().day,
    );
    final tasks = _tasksByDay[today] ?? [];

    if (tasks.isEmpty) {
      return const Center(child: Text('No tasks for this day'));
    }

    return ListView.builder(
      itemCount: tasks.length,
      itemBuilder: (context, index) {
        final task = tasks[index];
        return _buildTaskTile(task);
      },
    );
  }
}

const List<String> _weekdayShort = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];