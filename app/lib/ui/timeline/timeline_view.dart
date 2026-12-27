import 'package:flutter/material.dart';
import '../../core/colors.dart';
import '../../data/models.dart';
import '../../data/repo/task_repo.dart';
import 'time_slot.dart';

class TimelineView extends StatefulWidget {
  final TaskRepo taskRepo;
  final String userId;

  const TimelineView({
    super.key,
    required this.taskRepo,
    required this.userId,
  });

  @override
  State<TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends State<TimelineView> {
  DateTime _currentDate = DateTime.now();
  String _zoomLevel = 'week'; // 'week' or 'month'
  List<TaskModel> _tasks = [];
  bool _isLoading = true;

  // Drag state
  String? _draggingTaskId;
  bool _isResizing = false;
  DateTime? _dragOriginalStart;
  DateTime? _dragOriginalDue;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    setState(() => _isLoading = true);
    try {
      final tasks = await widget.taskRepo.all(completed: false);
      setState(() {
        _tasks = tasks.where((t) => t.start != null && t.due != null).toList();
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  List<DateTime> _getVisibleDays() {
    final days = <DateTime>[];
    final count = _zoomLevel == 'week' ? 7 : 30;
    // Start from beginning of current week/month
    final start = _zoomLevel == 'week'
        ? _currentDate.subtract(Duration(days: _currentDate.weekday - 1))
        : DateTime(_currentDate.year, _currentDate.month, 1);

    for (int i = 0; i < count; i++) {
      days.add(start.add(Duration(days: i)));
    }
    return days;
  }

  void _previousPeriod() {
    setState(() {
      _currentDate = _zoomLevel == 'week'
          ? _currentDate.subtract(const Duration(days: 7))
          : DateTime(_currentDate.year, _currentDate.month - 1, 1);
    });
  }

  void _nextPeriod() {
    setState(() {
      _currentDate = _zoomLevel == 'week'
          ? _currentDate.add(const Duration(days: 7))
          : DateTime(_currentDate.year, _currentDate.month + 1, 1);
    });
  }

  Future<void> _rescheduleTask(String taskId, DateTime newStart, DateTime newDue) async {
    final task = await widget.taskRepo.get(taskId);
    if (task != null) {
      await widget.taskRepo.update(task, start: newStart, due: newDue);
      _loadTasks();
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleDays = _getVisibleDays();
    const slotHeight = 40.0;
    const hours = 18; // 6am to midnight = 18 hours * 2 slots = 36 slots

    return Scaffold(
      appBar: AppBar(
        title: const Text('Timeline'),
        actions: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: _previousPeriod,
          ),
          Center(
            child: Text(
              _zoomLevel == 'week'
                  ? '${visibleDays.first.month}/${visibleDays.first.day} - ${visibleDays.last.month}/${visibleDays.last.day}'
                  : '${_currentDate.year}-${_currentDate.month.toString().padLeft(2, '0')}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: _nextPeriod,
          ),
          const SizedBox(width: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'week', label: Text('Week')),
              ButtonSegment(value: 'month', label: Text('Month')),
            ],
            selected: {_zoomLevel},
            onSelectionChanged: (v) => setState(() => _zoomLevel = v.first),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Row(
              children: [
                // Time axis
                SizedBox(
                  width: 60,
                  child: ListView.builder(
                    itemCount: hours * 2,
                    itemBuilder: (context, index) {
                      final hour = 6 + (index ~/ 2);
                      final isHourStart = index % 2 == 0;
                      return Container(
                        height: slotHeight,
                        alignment: Alignment.topRight,
                        padding: const EdgeInsets.only(right: 8, top: 4),
                        child: isHourStart
                            ? Text(
                                '$hour:00',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context).colorScheme.outline,
                                ),
                              )
                            : null,
                      );
                    },
                  ),
                ),
                // Day columns
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: visibleDays.map((day) {
                        return Container(
                          width: _zoomLevel == 'week' ? 140 : 80,
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(
                                color: Theme.of(context).dividerColor,
                                width: 0.5,
                              ),
                            ),
                          ),
                          child: Column(
                            children: [
                              // Day header
                              Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
                                child: Column(
                                  children: [
                                    Text(
                                      ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][day.weekday - 1],
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      '${day.day}',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: day.day == DateTime.now().day &&
                                                day.month == DateTime.now().month &&
                                                day.year == DateTime.now().year
                                            ? Theme.of(context).colorScheme.primary
                                            : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Slots column
                              Expanded(
                                child: Stack(
                                  children: [
                                    // Grid lines
                                    Column(
                                      children: List.generate(
                                        hours * 2,
                                        (slotIdx) => Container(
                                          height: slotHeight,
                                          decoration: BoxDecoration(
                                            border: Border(
                                              bottom: BorderSide(
                                                color: Theme.of(context).dividerColor.withOpacity(0.3),
                                                width: slotIdx % 2 == 0 ? 1 : 0.2,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Task blocks for this day
                                    ..._tasks.where((t) {
                                      final start = t.start!;
                                      return start.year == day.year &&
                                          start.month == day.month &&
                                          start.day == day.day;
                                    }).map((t) {
                                      final start = t.start!;
                                      final due = t.due ?? start.add(const Duration(hours: 1));

                                      final startMinutes = (start.hour - 6) * 60 + start.minute;
                                      final durationMinutes = due.difference(start).inMinutes;

                                      final top = (startMinutes / 30) * slotHeight;
                                      final height = (durationMinutes / 30) * slotHeight;

                                      return Positioned(
                                        top: top < 0 ? 0 : top,
                                        left: 4,
                                        right: 4,
                                        height: height < slotHeight ? slotHeight : height,
                                        child: GestureDetector(
                                          onPanStart: (_) {
                                            setState(() {
                                              _draggingTaskId = t.id;
                                              _dragOriginalStart = start;
                                              _dragOriginalDue = due;
                                            });
                                          },
                                          onPanUpdate: (details) {
                                            // Simple drag simulation: drag vertical moves start time
                                            if (_draggingTaskId == t.id && _dragOriginalStart != null && _dragOriginalDue != null) {
                                              final deltaMinutes = (details.delta.dy / slotHeight * 30).round();
                                              if (deltaMinutes != 0) {
                                                final newStart = _dragOriginalStart!.add(Duration(minutes: deltaMinutes));
                                                final duration = _dragOriginalDue!.difference(_dragOriginalStart!);
                                                final newDue = newStart.add(duration);
                                                _rescheduleTask(t.id, newStart, newDue);
                                                _dragOriginalStart = newStart;
                                                _dragOriginalDue = newDue;
                                              }
                                            }
                                          },
                                          onPanEnd: (_) {
                                            setState(() {
                                              _draggingTaskId = null;
                                              _dragOriginalStart = null;
                                              _dragOriginalDue = null;
                                            });
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: BoxDecoration(
                                              color: paletteColor(0).withOpacity(0.85),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: Colors.white.withOpacity(0.5)),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  t.title,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                if (height > slotHeight * 1.5)
                                                  Text(
                                                    '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')} - ${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}',
                                                    style: TextStyle(
                                                      color: Colors.white.withOpacity(0.9),
                                                      fontSize: 10,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
