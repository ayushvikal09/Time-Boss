import 'package:flutter/material.dart';
import 'package:ticktick/core/nlp_parser.dart';
import 'package:ticktick/data/repo/task_repo.dart';
import 'package:ticktick/data/repo/list_repo.dart';
import 'package:ticktick/ui/lists/tags_chips.dart';

/// A bottom sheet that appears when the FAB is pressed.
/// Provides an NLP-preview field that parses the input in real-time.
class QuickAddSheet extends StatefulWidget {
  final Color listColor;
  final String initialList;
  final ValueChanged<String> onSubmit;
  final ValueChanged<String> onTitleChanged;
  final ValueChanged<List<String>> onTagsChanged;
  final VoidCallback onClose;

  const QuickAddSheet({
    required this.listColor,
    this.initialList = 'today',
    required this.onSubmit,
    required this.onTitleChanged,
    required this.onTagsChanged,
    required this.onClose,
    Key? key,
  }) : super(key: key);

  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  final _controller = TextEditingController();
  ParsedTask? _parsed;
  bool _isParsing = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (_isParsing) return;
    setState(() {
      _isParsing = true;
    });
    // Small delay to let user finish typing
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        final input = _controller.text.trim();
        if (input.isNotEmpty) {
          final parsed = parseTaskInput(input);
          if (parsed.title.isNotEmpty) {
            setState(() {
              _parsed = parsed;
            });
          }
        }
        setState(() {
          _isParsing = false;
        });
      }
    });
  }

  void _onSubmit() {
    final input = _controller.text.trim();
    if (input.isNotEmpty) {
      widget.onSubmit(input);
    }
    widget.onClose();
  }

  void _onAddTag(String tag) {
    widget.onTagsChanged([...widget.onTagsChanged(const []), tag]);
  }

  void _onRemoveTag(String tag) {
    final current = List<String>.from(widget.onTagsChanged(const []));
    current.remove(tag);
    widget.onTagsChanged(current);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0x1A000000) : Colors.white;

    return Container(
      height: _computeHeight(),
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
            // Drag handle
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

            // Title field
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: TextField(
                controller: _controller,
                decoration: InputDecoration(
                  hintText: 'What needs to be done?',
                  border: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: isDark ? Colors.grey[700]! : Colors.grey[300],
                    ),
                  ),
                  filled: true,
                  fillColor: isDark ? const Color(0x1A000000) : Colors.grey[100],
                  hintStyle: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[500]),
                ),
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontSize: 16,
                ),
                onSubmitted: (_) => _onSubmit(),
              ),
            ),

            // NLP preview chips
            if (_parsed != null && _parsed!.title.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  'Preview:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF5B9DF9),
                  ),
                ),
              ),
              _buildNlpPreview(),
              const SizedBox(height: 8),
            ],

            // Action buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: widget.onClose,
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _onSubmit,
                      child: const Text('Add'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _computeHeight() {
    // Dynamic height based on whether we have a preview
    final baseHeight = 300.0;
    final previewHeight = _parsed != null ? 120.0 : 0.0;
    return baseHeight + previewHeight;
  }

  Widget _buildNlpPreview() {
    final parsed = _parsed!;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16.0),
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: isDark ? const Color(0x1A2A6BFF) : Color(0x1A5B9DF9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title preview
          Text(
            parsed.title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white : Colors.black87,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),

          const SizedBox(height: 6),

          // Tags chips
          if (parsed.tags.isNotEmpty) ...[
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: parsed.tags.map((tag) => _TagChip(label: tag)).toList(),
            ),
            const SizedBox(height: 4),
          ],

          // Priority dot
          if (parsed.priority != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: priorityColorInt(parsed.priority!),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              'Priority ${_priorityLabel(parsed.priority!)}',
              style: TextStyle(
                fontSize: 10,
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
          ],

          // Due date
          if (parsed.due != null) ...[
            const SizedBox(height: 4),
            Text(
              'Due: ${_formatDueDateShort(parsed.due!)}',
              style: TextStyle(
                fontSize: 10,
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
          ],

          // Start time
          if (parsed.start != null) ...[
            const SizedBox(height: 4),
            Text(
              'Start: ${_formatTimeShort(parsed.start!)}',
              style: TextStyle(
                fontSize: 10,
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _TagChip({required String label}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isDark ? Color(0x1AFFFFFF) : Color(0x1A000000),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          color: Color(0xFF5B9DF9),
        ),
      ),
    );
  }

  String _formatDueDateShort(DateTime date) {
    final today = DateTime.now();
    final isSameDay = date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;
    final isTomorrow = date.year == today.year &&
        date.month == today.month &&
        date.day == today.day + 1;

    if (isSameDay) return 'Today';
    if (isTomorrow) return 'Tomorrow';
    return '${_monthName(date.month)} ${date.day}';
  }

  String _formatTimeShort(DateTime time) {
    final hour = time.hour;
    final minute = time.minute;
    final amPm = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour > 12 ? hour - 12 : hour == 0 ? 12 : hour;
    final minuteStr = minute < 10 ? '0$minute' : '$minute';
    return '$displayHour:$minuteStr $amPm';
  }

  String _priorityLabel(int priority) {
    const labels = ['No priority', 'High', 'Medium', 'Low'];
    return labels[priority] ?? 'No priority';
  }
}