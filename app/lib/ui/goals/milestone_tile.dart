import 'package:flutter/material.dart';

class MilestoneTile extends StatelessWidget {
  final Map<String, dynamic> milestone;
  final ValueChanged<bool?>? onChanged;

  const MilestoneTile({
    super.key,
    required this.milestone,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final title = milestone['title'] as String? ?? '';
    final completed = milestone['completed'] as bool? ?? false;
    final due = milestone['due'] as String?;

    return CheckboxListTile(
      title: Text(
        title,
        style: TextStyle(
          decoration: completed ? TextDecoration.lineThrough : null,
          color: completed ? Theme.of(context).colorScheme.outline : null,
        ),
      ),
      subtitle: due != null ? Text('Due: $due', style: const TextStyle(fontSize: 12)) : null,
      value: completed,
      onChanged: onChanged,
      controlAffinity: ListTileControlAffinity.leading,
      dense: true,
    );
  }
}
