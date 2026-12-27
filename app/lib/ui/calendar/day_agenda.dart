import 'package:flutter/material.dart';
import '../../data/models.dart';
import '../../data/repo/task_repo.dart';
import '../../core/colors.dart';

/// A day-agenda view showing all tasks for a single day lining up by time-of-day.
/// Tasks are displayed as colored lanes with their due time and list color indicator.
class DayAgenda extends StatefulWidget {
  final TaskRepo taskRepo;
  final String userId;
  final List<ListModel>? lists;
  final DateTime day;
  final ValueChanged<Map<String, dynamic>>? onTaskRescheduled;

  const DayAgenda({
    super.key,
    required this.taskRepo,
    required this.userId,
    required this.day,
    this.lists,
    this.onTaskRescheduled,
  });

  @override
  State<DayAgenda> createState() => _DayAgendaState();
}

class _DayAgendaState extends State<DayAgenda> {
  late final List<Map<String, dynamic>> _tasks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    final allTasks = await widget.taskRepo.all();
    final dayStart =
        DateTime(widget.day.year, widget.day.month, widget.day.day);
    final dayEnd = DateTime(
      widget.day.year,
      widget.day.month,
      widget.day.day,
      23,
      59,
      59,
    );

    final tasksForDay = <Map<String, dynamic>>[];
    for (final task in allTasks) {
      if (task.due != null &&
          task.due!.isAfter(dayStart.subtract(const Duration(seconds: 1))) &&
          task.due!.isBefore(dayEnd.add(const Duration(seconds: 1)))) {
        tasksForDay.add({
          'id': task.id,
          'title': task.title,
          'listId': task.listId,
          'hour': task.due!.hour,
          'minute': task.due!.minute,
          'priority': task.priority,
          'due': task.due,
        });
      }
    }

    // Sort by time of day
    tasksForDay.sort((a, b) {
      final aMinutes = (a['hour'] as int) * 60 + (a['minute'] as int);
      final bMinutes = (b['hour'] as int) * 60 + (b['minute'] as int);
      return aMinutes.compareTo(bMinutes);
    });

    setState(() {
      _tasks.addAll(tasksForDay);
      _isLoading = false;
    });
  }

  Color _getColorForList(String? listId) {
    if (listId == null || widget.lists == null) {
      return paletteColor(0);
    }
    final index = widget.lists!.indexWhere((l) => l.id == listId);
    return paletteColor(index >= 0 ? index : 0);
  }

  Color _getPriorityColor(int priority) {
    const priorityPalette = [
      Color(0x00000000), // none/transparent
      Color(0xFFF44336), // red
      Color(0xFFFF9800), // orange
      Color(0xFFFFC107), // yellow
    ];
    return priority >= 0 && priority < priorityPalette.length
        ? priorityPalette[priority]
        : Colors.transparent;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_tasks.isEmpty) {
      return const Center(child: Text('No tasks scheduled for this day'));
    }

    return ListView.separated(
      itemCount: _tasks.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final task = _tasks[index];
        return _buildTaskTile(task);
      },
    );
  }

  Widget _buildTaskTile(Map<String, dynamic> task) {
    final color = _getColorForList(task['listId'] as String?);
    final hour = task['hour'] as int;
    final minute = task['minute'] as int;
    final priority = task['priority'] as int? ?? 0;
    final title = task['title'] as String;

    return GestureDetector(
      onLongPress: () {
        // Could show context menu for rescheduling
      },
      child: ListTile(
        leading: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 6,
              height: 16,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _getPriorityColor(priority),
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 14),
        ),
        subtitle: Text(
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        trailing: const Icon(Icons.drag_handle, color: Colors.grey),
      ),
    );
  }
}