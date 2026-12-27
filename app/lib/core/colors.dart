import 'dart:ui';

/// 12-color list palette (index into `lists.color`).
const List<int> listPalette = [
  0xFF5B9DF9, // blue
  0xFF2FC4BE, // teal
  0xFF4BC487, // green
  0xFF8D84EA, // purple
  0xFFE5699B, // pink
  0xFFF97E5B, // orange
  0xFFF9AF5B, // amber
  0xFF9FD356, // lime
  0xFF5B73C7, // indigo
  0xFFB0688E, // mauve
  0xFF6BA8C7, // cyan
  0xFFB4B4C8, // gray
];

Color paletteColor(int index) =>
    index >= 0 && index < listPalette.length
        ? Color(listPalette[index])
        : const Color(0xFF9E9E9E);

/// Priority flag colors, 0..3 (TickTick-style: none/red/orange/yellow).
const List<int> priorityPalette = [
  0x00000000,
  0xFFF44336,
  0xFFFF9800,
  0xFFFFC107,
];

Color priorityColor(int priority) =>
    priority >= 0 && priority < priorityPalette.length
        ? Color(priorityPalette[priority])
        : const Color(0x00000000);
