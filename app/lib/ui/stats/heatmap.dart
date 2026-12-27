/// GitHub-style completion heatmap for pomodoro sessions.
///
/// Shows daily focus activity as a grid where cell color intensity
/// represents number of completed sessions per day.
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/models.dart';
import '../../data/repo/pomodoro_repo.dart';

/// Color palette for the heatmap, from light (low activity) to dark (high activity)
class HeatmapColors {
  static const Color light = Color(0xFFE8EDF5); // Very light blue-gray
  static const Color lightMedium = Color(0xFFC0C8D1);
  static const Color medium = Color(0xFF96A0AA);
  static const Color mediumDark = Color(0xFF6B7682);
  static const Color dark = Color(0xFF3A4257);
  static const Color veryDark = Color(0xFF1F2430);

  /// Get color based on session count (0-4+ sessions)
  static Color fromCount(int count) {
    if (count <= 0) return light;
    if (count == 1) return lightMedium;
    if (count == 2) return medium;
    if (count == 3) return mediumDark;
    return veryDark;
  }
}

/// Data point for a single day in the heatmap
class HeatmapDay {
  final DateTime date;
  final int sessionCount;
  final bool hasData;

  HeatmapDay({
    required this.date,
    required this.sessionCount,
    required this.hasData,
  });

  factory HeatmapDay.fromSession(PomodoroSessionModel session) {
    return HeatmapDay(
      date: session.startedAt,
      sessionCount: 1,
      hasData: session.completed,
    );
  }

  HeatmapDay copyWith({int? sessionCount, bool? hasData}) {
    return HeatmapDay(
      date: date,
      sessionCount: sessionCount ?? this.sessionCount,
      hasData: hasData ?? this.hasData,
    );
  }
}

/// Generates a heatmap from pomodoro sessions
class HeatmapGenerator {
  /// Create heatmap days from a list of sessions
  static List<HeatmapDay> fromSessions(List<PomodoroSessionModel> sessions) {
    final Map<DateTime, HeatmapDay> days = {};

    for (final session in sessions) {
      final date = DateTime(session.startedAt.year, session.startedAt.month, session.startedAt.day);

      if (days[date] == null) {
        days[date] = HeatmapDay(date: date, sessionCount: 0, hasData: false);
      }

      final existing = days[date]!;
      // Count only completed sessions for the heatmap intensity
      if (existing.hasData && session.completed) {
        days[date] = existing.copyWith(sessionCount: existing.sessionCount + 1);
      } else if (!existing.hasData && session.completed) {
        days[date] = existing.copyWith(hasData: true, sessionCount: 1);
      } else if (existing.hasData && !session.completed) {
        // Incomplete session - don't count toward heatmap intensity
        // but mark that we have data for this day
        days[date] = existing.copyWith(hasData: true);
      }
    }

    return days.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  /// Get the maximum session count for color scaling
  static int maxCount(List<HeatmapDay> days) {
    if (days.isEmpty) return 0;
    return days.map((d) => d.sessionCount).reduce(max);
  }

  /// Calculate the color for a day cell
  static Color cellColor(HeatmapDay day) {
    return HeatmapColors.fromCount(day.sessionCount);
  }

  /// Build the GitHub-style calendar grid
  static Widget buildGrid({
    required List<HeatmapDay> days,
    required Function(DateTime onDayTap) onDayTap,
    required DateTime firstDay,
    required DateTime lastDay,
  }) {
    // Generate all dates in range
    final allDates = <DateTime>[];
    var current = firstDay;
    while (current.isBefore(lastDay) || current.isAtSameMomentAs(lastDay)) {
      allDates.add(current);
      current = current.add(const Duration(days: 1));
    }

    // Create grid cells
    final cells = <Widget>[];
    for (int i = 0; i < allDates.length; i++) {
      final date = allDates[i];
      final dayData = days.firstWhere(
        (d) => d.date.year == date.year &&
            d.date.month == date.month &&
            d.date.day == date.day,
        orElse: () => HeatmapDay(date: date, sessionCount: 0, hasData: false),
      );

      final color = cellColor(dayData);
      final isCurrentMonth = date.month == firstDay.month;

      cells.add(
        GestureDetector(
          onTap: () => onDayTap(date),
          child: Container(
            width: 1,
            height: 1,
            color: isCurrentMonth ? color : color.withOpacity(0.3),
            margin: const EdgeInsets.all(0.5),
          ),
        ),
      );
    }

    return GridView.count(
      crossAxisCount: 7,
      mainAxisExtent: 1,
      children: cells,
      padding: const EdgeInsets.all(8),
    );
  }
}

/// Widget that displays the GitHub-style heatmap
class HeatmapDashboard extends StatefulWidget {
  const HeatmapDashboard({
    super.key,
    required this.sessions,
    required this.dateRange,
  });

  final List<PomodoroSessionModel> sessions;
  final DateTimeRange dateRange;

  @override
  State<HeatmapDashboard> createState() => _HeatmapDashboardState();
}

class _HeatmapDashboardState extends State<HeatmapDashboard> {
  late List<HeatmapDay> _heatmapDays;

  @override
  void initState() {
    super.initState();
    _heatmapDays = HeatmapGenerator.fromSessions(widget.sessions);
  }

  @override
  Widget build(BuildContext context) {
    final maxCount = HeatmapGenerator.maxCount(_heatmapDays);
    final firstDay = widget.dateRange.start;
    final lastDay = widget.dateRange.end;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Focus Activity',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            // Color legend
            _buildLegend(maxCount),
            const SizedBox(height: 16),
            Expanded(
              child: HeatmapGenerator.buildGrid(
                days: _heatmapDays,
                onDayTap: (date) {
                  // Show details for this day
                  final daySessions =
                      widget.sessions.where((s) =>
                          s.startedAt.year == date.year &&
                              s.startedAt.month == date.month &&
                              s.startedAt.day == date.day).toList();
                  // Could show a bottom sheet with session details
                },
                firstDay: firstDay,
                lastDay: lastDay,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Sessions: ${_heatmapDays.where((d) => d.hasData).length} days with activity',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegend(int maxCount) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('Low'),
        Text(maxCount >= 4 ? '4+' : '$maxCount'),
      ],
    );
  }
}