import 'package:flutter/material.dart';

/// A single subtask tile with a completion toggle.
class SubtaskTile extends StatelessWidget {
  final String id;
  final String title;
  final bool isCompleted;
  final ValueChanged<bool> onToggle;
  final Color? color;
  final bool isEditing;
  final Function(String, String)? onEdit; // (subtaskId, newTitle)

  const SubtaskTile({
    required this.id,
    required this.title,
    this.isCompleted = false,
    required this.onToggle,
    this.color,
    this.isEditing = false,
    this.onEdit,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0x1A000000) : Colors.white;

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            // Checkbox
            Theme(
              data: Theme.of(context).copyWith(splashColor: Colors.transparent),
              child: Checkbox(
                value: isCompleted,
                onChanged: isEditing ? null : (bool? val) {
                  if (val != null) onToggle(val);
                },
                activeColor: color ?? const Color(0xFF5B9DF9),
              ),
            ),
            const SizedBox(width: 8),

            // Subtask text
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  decoration: isCompleted ? TextDecoration.lineThrough : null,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}