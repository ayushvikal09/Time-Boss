import 'package:flutter/material.dart';
import 'package:ticktick/core/colors.dart';
import 'package:ticktick/data/models.dart';

/// A single row representing a task in the list view.
/// Handles priority color, due date chip, completion checkbox, and subtasks.
class TaskRow extends StatelessWidget {
  final TaskModel task;
  final List<ListModel> lists;
  final Color listColor;
  final ValueChanged<TaskModel> onToggle;
  final ValueChanged<TaskModel> onDelete;
  final ValueChanged<TaskModel> onPriorityChanged;
  final ValueChanged<String> onTitleChanged;
  final Function(TaskModel) onSubtasksUpdated;
  final Function(String, String) onSubtaskEdited; // (subtaskId, newTitle)
  final VoidCallback onDetailTap;
  final bool isEditing;
  final String userId;

  const TaskRow({
    required this.task,
    required this.lists,
    required this.listColor,
    required this.onToggle,
    required this.onDelete,
    required this.onPriorityChanged,
    required this.onTitleChanged,
    required this.onSubtasksUpdated,
    required this.onSubtaskEdited,
    required this.onDetailTap,
    this.isEditing = false,
    required this.userId,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0x1A000000) : Colors.white;
    final priorityColor = priorityColorInt(task.priority);

    // Build due date chip
    final dueWidget = _buildDueDateChip(context);

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(bottom: BorderSide(color: isDark ? Colors.grey[700]! : Colors.grey[300])),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onDetailTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                // Checkbox
                Theme(
                  data: Theme.of(context).copyWith(splashColor: Colors.transparent),
                  child: Checkbox(
                    value: task.completed,
                    onChanged: isEditing ? null : (bool? val) {
                      if (val != null) {
                        onToggle(task.copyWith(completed: val));
                      }
                    },
                    activeColor: priorityColor,
                  ),
                ),
                const SizedBox(width: 12),

                // Priority dot
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: priorityColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),

                // Title
                Expanded(
                  child: Text(
                    task.title,
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      decoration: task.completed ? TextDecoration.lineThrough : null,
                      fontSize: 14,
                    ),
                  ),
                ),

                // Due date chip
                dueWidget,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDueDateChip(BuildContext context) {
    if (task.due == null) return const SizedBox.shrink();

    final dueDate = task.due!;
    final today = DateTime.now();
    final isSameDay = dueDate.year == today.year &&
        dueDate.month == today.month &&
        dueDate.day == today.day;
    final isPast = dueDate.isBefore(today) && !isSameDay;
    final isTomorrow = dueDate.year == today.year &&
        dueDate.month == today.month &&
        dueDate.day == today.day + 1;

    String formatted;
    if (isSameDay) {
      formatted = 'Due today';
    } else if (isTomorrow) {
      formatted = 'Due tomorrow';
    } else {
      formatted = 'Due ${_monthName(dueDate.month)} ${dueDate.day}';
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0x1A000000) : Color(0x1A5B9DF9);
    final textColor = isDark ? Colors.white : const Color(0xFF5B9DF9);

    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        formatted,
        style: TextStyle(
          color: textColor,
          fontSize: 10,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  String _monthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[month - 1];
  }
}