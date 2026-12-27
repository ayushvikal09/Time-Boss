import 'package:flutter/material.dart';

/// A single tag chip with close (x) button.
class TagsChip extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onRemoved;
  final bool isSelected;

  const TagsChip({
    required this.label,
    this.color = const Color(0xFF5B9DF9),
    required this.onRemoved,
    this.isSelected = true,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chipColor = isSelected ? color : Color(0x1AFFFFFF);
    final textColor = isSelected ? Colors.white : color;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      child: ChoiceChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 4),
            Expanded(child: Text(label)),
            if (isSelected)
              IconButton(
                icon: const Icon(Icons.close, size: 14),
                onPressed: onRemoved,
              ),
          ],
        ),
        selected: isSelected,
        selectedColor: color,
        backgroundColor: chipColor,
        labelStyle: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        onSelected: (_) {},
      ),
    );
  }
}

/// A scrollable horizontal tag bar.
class TagsBar extends StatelessWidget {
  final List<String> tags;
  final Color? listColor;
  final Function(String, String) onTagChanged; // (tag, action: 'add'/'remove')

  const TagsBar({
    required this.tags,
    this.listColor,
    required this.onTagChanged,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chipBackground = isDark ? const Color(0x1A000000) : Colors.white;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ...tags.map((tag) => TagsChip(
            label: tag,
            color: listColor ?? const Color(0xFF5B9DF9),
            onRemoved: () => onTagChanged(tag, 'remove'),
            isSelected: true,
          )),
        ],
      ),
    );
  }
}