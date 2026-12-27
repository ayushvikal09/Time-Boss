import 'dart:math';
import 'package:flutter/material.dart' show Color;

/// A 30-minute time slot in the horizontal timeline grid.
/// The timeline shows days along the X axis and 30-min slots along the Y axis.
class TimeSlot {
  /// The day (DateTime) this slot belongs to
  final DateTime day;
  /// The slot index (0 = midnight/6am start, each index = 30 minutes)
  final int index;
  /// The start time of this slot
  DateTime get start => DateTime(day.year, day.month, day.day, (index * 30) ~/ 60, (index * 30) % 60);
  /// The end time of this slot (exclusive)
  DateTime get end => start.add(const Duration(minutes: 30));

  TimeSlot({required this.day, required this.index});

  /// Converts a DateTime to a TimeSlot index (30-min grid, starting at 6am)
  /// Slot 0 = 6:00am, slot 48 = next day 6:00am (16 hours = 48 slots)
  static TimeSlot fromDateTime(DateTime dateTime, {int startHour = 6}) {
    final day = DateTime(dateTime.year, dateTime.month, dateTime.day);
    final minutesFromStart = (dateTime.hour - startHour) * 60 + dateTime.minute;
    if (minutesFromStart < 0) {
      // Before start hour - put on previous day's last slot
      final prevDay = day.subtract(const Duration(days: 1));
      final prevMinutes = (startHour * 60) - minutesFromStart;
      final idx = (prevMinutes ~/ 30);
      return TimeSlot(day: prevDay, index: idx);
    }
    final idx = minutesFromStart ~/ 30;
    if (idx >= 48) {
      // After 6pm - put on next day's first slot
      final nextDay = day.add(const Duration(days: 1));
      return TimeSlot(day: nextDay, index: 0);
    }
    return TimeSlot(day: day, index: idx);
  }

  /// Converts a TimeSlot back to a DateTime (midpoint of the slot)
  DateTime get midpoint => start.add(const Duration(minutes: 15));

  /// Checks if this slot overlaps with another
  bool overlapsWith(TimeSlot other) {
    return start.isBefore(other.end) && other.start.isBefore(end);
  }

  /// Checks if this slot contains a given DateTime
  bool contains(DateTime dateTime) {
    return dateTime.isAfter(start) && dateTime.isBefore(end);
  }

  /// Gets the display label for this slot (e.g., "6:00", "6:30", etc.)
  String get label {
    final hour = start.hour;
    final minute = start.minute;
    if (minute == 0) {
      return '$hour:00';
    }
    return '$hour:$minute';
  }
}

/// Base class for a task block in the timeline
class TimelineBlock {
  /// The task ID
  final String id;
  /// The task title
  final String title;
  /// The task color (from list palette)
  final Color color;
  /// The task's start date/time
  final DateTime start;
  /// The task's due date/time
  final DateTime due;
  /// Whether the block is being dragged
  bool isDragging = false;
  /// The offset during drag (for smooth animation)
  double dragOffset = 0.0;

  TimelineBlock({
    required this.id,
    required this.title,
    required this.color,
    required this.start,
    required this.due,
  });

  /// Converts to a list of TimeSlots covering the block's duration
  List<TimeSlot> getSlots({int startHour = 6}) {
    final startSlot = TimeSlot.fromDateTime(start, startHour: startHour);
    final endSlot = TimeSlot.fromDateTime(due, startHour: startHour);

    final slots = <TimeSlot>[];
    var current = startSlot;
    while (current.index <= endSlot.index && current.day <= endSlot.day) {
      slots.add(current);
      // Move to next slot, handle day boundary
      if (current.day < endSlot.day) {
        // Jump to same slot index on next day
        current = TimeSlot(day: current.day.add(const Duration(days: 1)), index: current.index);
      } else {
        current = TimeSlot(day: current.day, index: current.index + 1);
        if (current.index >= 48) {
          current = TimeSlot(day: current.day.add(const Duration(days: 1)), index: 0);
        }
      }
    }
    return slots;
  }

  /// Get the horizontal span in slots (for rendering)
  int get span => due.difference(start).inMinutes ~/ 30;

  /// Get vertical position as a fraction of the timeline height
  double getVerticalPosition({double slotHeight = 32.0}) {
    // Position based on start time, starting from 6am
    final minutesFromStart = (start.hour - 6) * 60 + start.minute;
    if (minutesFromStart < 0) return 0.0;
    return minutesFromStart / 30 * slotHeight;
  }

  /// Get the height in slots
  double getHeightInSlots({double slotHeight = 32.0}) {
    final totalMinutes = due.difference(start).inMinutes;
    final slotCount = totalMinutes ~/ 30 + (totalMinutes % 30 > 0 ? 1 : 0);
    return slotCount * slotHeight;
  }
}