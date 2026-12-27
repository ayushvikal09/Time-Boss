import 'package:flutter/material.dart';
import 'package:ticktick/core/colors.dart';
import 'package:ticktick/data/models.dart';
import 'subtask_tile.dart';
import 'tags_chips.dart';

/// A slide-up sheet that expands from the task row to show full details.
/// Shows subtasks, tags, notes, and priority/date info in an expanded view.
class TaskDetailSheet extends StatefulWidget {
  final TaskModel task;
  final List<ListModel> lists;
  final Color listColor;
  final ValueChanged<TaskModel> onToggle;
  final ValueChanged<TaskModel> onDelete;
  final ValueChanged<TaskModel> onPriorityChanged;
  final ValueChanged<TaskModel> onTitleChanged;
  final Function(TaskModel) onSubtasksUpdated;
  final Function(String, String) onSubtaskEdited; // (subtaskId, newTitle)
  final VoidCallback onClose;
  final bool isEditing;
  final String userId;

  const TaskDetailSheet({
    required this.task,
    required this.lists,
    required this.listColor,
    required this.onToggle,
    required this.onDelete,
    required this.onPriorityChanged,
    required this.onTitleChanged,
    required this.onSubtasksUpdated,
    required this.onSubtaskEdited,
    required this.onClose,
    this.isEditing = false,
    required this.userId,
    Key? key,
  }) : super(key: key);

  @override
  State<TaskDetailSheet> createState() => _TaskDetailSheetState();
}

class _TaskDetailSheetState extends State<TaskDetailSheet>
    with SingleTickerProviderStateMixin {
  late TextEditingController _titleController;
  late FocusNode _titleFocusNode;
  late TabController _tabController;
  late ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task.title);
    _titleFocusNode = FocusNode();
    _tabController = TabController(length: 3, vsync: this);
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _titleFocusNode.dispose();
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0x1A000000) : Colors.white;
    final priorityColor = priorityColorInt(widget.task.priority);

    // Build subtasks
    final subtasks = widget.task.subtasks
        .map((s) => SubtaskTile(
          id: s['id'] ?? '',
          title: s['title'] ?? '',
          isCompleted: s['completed'] ?? false,
          onToggle: (val) => _onSubtaskToggle(s),
          color: priorityColor,
          onEdit: (subtaskId, newTitle) {
            widget.onSubtaskEdited(subtaskId, newTitle);
          },
          isEditing: widget.isEditing,
        ))
        .toList();

    return Container(
      height: _computeSheetHeight(subtasks),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          top: BorderSide(color: isDark ? Colors.grey[700]! : Colors.grey[300]),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            // Drag handle / grab area
            const Padding(
              padding: EdgeInsets.all(8.0),
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0x66000000),
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                  dimensions: Size(36, 4),
                ),
              ),
            ),

            // Tab bar for sections
            Container(
              height: 36,
              color: isDark ? const Color(0x1A000000) : Colors.grey[100],
              child: TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(text: 'Details'),
                  Tab(text: 'Subtasks'),
                  Tab(text: 'Tags'),
                ],
                labelColor: const Color(0xFF5B9DF9),
                unselectedLabelColor: isDark ? Colors.grey[300] : Colors.grey[600],
                indicatorColor: const Color(0xFF5B9DF9),
              ),
            ),

            // Expanded tab content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildDetailsTab(priorityColor),
                  _buildSubtasksTab(subtasks),
                  _buildTagsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _computeSheetHeight(List<Widget> subtasks) {
    // Base height + subtask heights + padding
    final baseHeight = 200.0;
    final subtaskHeight = subtasks.length * 50.0 + 16.0; // SubtaskTile height
    final maxHeight = 500.0;
    return (baseHeight + subtaskHeight).clamp(200.0, maxHeight);
  }

  Widget _buildDetailsTab(Color priorityColor) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final today = DateTime.now();

    // Format due date
    final dueText = widget.task.due != null
        ? _formatDueDate(widget.task.due!, today)
        : 'No due date';

    // Format start time
    final startText = widget.task.start != null
        ? _formatTime(widget.task.start!)
        : 'No start time';

    // Format repeat rule
    final repeatText = widget.task.repeatRule != null
        ? _formatRepeatRule(widget.task.repeatRule!)
        : 'No repeat';

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title input when editing
          if (widget.isEditing)
            TextField(
              controller: _titleController,
              focusNode: _titleFocusNode,
              decoration: const InputDecoration(
                hintText: 'Task title',
                border: InputBorder.none,
              ),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
              onChanged: (val) =>
                  widget.onTitleChanged(widget.task.copyWith(title: val)),
            )
          else
            Text(
              widget.task.title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),

          const SizedBox(height: 12),

          // Priority row
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: priorityColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Priority ${_priorityLabel(widget.task.priority)}',
                style: TextStyle(
                  color: isDark ? Colors.grey[300] : Colors.grey[600],
                  fontSize: 12,
                ),
              ),
            ],
          ),

          const Divider(height: 24),

          // Due date row
          _detailRow(
            context,
            icon: Icons.calendar_today,
            label: 'Due date',
            value: dueText,
          ),

          // Start time row
          _detailRow(
            context,
            icon: Icons.access_time,
            label: 'Start',
            value: startText,
          ),

          // Repeat row
          _detailRow(
            context,
            icon: Icons.loop,
            label: 'Repeat',
            value: repeatText,
          ),

          const Spacer(),

          // Action buttons at bottom
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: widget.onDelete,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Delete'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.onClose,
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubtasksTab(List<Widget> subtasks) {
    if (subtasks.isEmpty) {
      return const Center(
        child: Text('No subtasks'),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: subtasks,
    );
  }

  Widget _buildTagsTab() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (widget.task.tags.isEmpty) {
      return const Center(
        child: Text('No tags'),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: widget.task.tags.map((tag) {
          return TagsChip(
            label: tag,
            color: widget.listColor,
            onRemoved: () => _onTagRemoved(tag),
            isSelected: true,
          );
        }).toList(),
      ),
    );
  }

  Widget _detailRow(BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = isDark ? Colors.grey[300] : Colors.grey[600];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 12,
              color: iconColor,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDueDate(DateTime date, DateTime today) {
    final isSameDay = date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
    final isPast = date.isBefore(today) && !isSameDay;
    final isTomorrow = date.year == today.year &&
        date.month == today.month &&
        date.day == today.day + 1;

    if (isSameDay) return 'Today';
    if (isTomorrow) return 'Tomorrow';
    return '${_monthName(date.month)} ${date.day}, ${date.year}';
  }

  String _formatTime(DateTime time) {
    final hour = time.hour;
    final minute = time.minute;
    final amPm = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour > 12 ? hour - 12 : hour == 0 ? 12 : hour;
    final minuteStr = minute < 10 ? '0$minute' : '$minute';

    return '$displayHour:$minuteStr $amPm';
  }

  String _formatRepeatRule(String rule) {
    if (rule == 'daily') return 'Daily';
    if (rule == 'weekly') return 'Weekly';
    if (rule == 'monthly') return 'Monthly';
    if (rule == 'yearly') return 'Yearly';
    if (rule.startsWith('every')) {
      final rest = rule.replaceFirst('every', '').trim();
      return 'Every $rest';
    }
    return rule;
  }

  String _monthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[month - 1];
  }

  String _priorityLabel(int priority) {
    const labels = ['No priority', 'High', 'Medium', 'Low'];
    return labels[priority] ?? 'No priority';
  }

  // Event handlers
  void _onSubtaskToggle(Map<String, dynamic> subtask) {
    final newCompleted = !(subtask['completed'] ?? false);
    final updated = Map<String, dynamic>.from(subtask);
    updated['completed'] = newCompleted;
    final newSubtasks = widget.task.subtasks.map((s) {
      if (s['id'] == subtask['id']) return updated;
      return s;
    }).toList();
    widget.onSubtasksUpdated(widget.task.copyWith(subtasks: newSubtasks));
  }

  void _onTagRemoved(String tag) {
    final newTags = widget.task.tags.where((t) => t != tag).toList();
    widget.onTitleChanged(widget.task.copyWith(tags: newTags));
  }
}