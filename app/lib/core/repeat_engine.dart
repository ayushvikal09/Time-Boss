/// Repeat-rule parsing + next-occurrence computation.
///
/// Serialized forms (stored in `tasks.repeat_rule`):
/// - `daily` / `weekly` / `monthly` / `yearly`
/// - `weekly:1,3,5` — custom weekdays (0=Sun … 6=Sat)
/// - `monthly:15` — 15th of each month
/// - `every:2:day` / `every:3:week` / `every:4:month`

enum RepeatUnit { day, week, month, year, weekdays }

class RepeatRule {
  const RepeatRule({
    required this.unit,
    this.n = 1,
    this.weekdays = const [],
    this.dayOfMonth,
  });

  final RepeatUnit unit;
  final int n;
  final List<int> weekdays; // 0=Sun..6=Sat, when [unit] == weekdays
  final int? dayOfMonth;

  static RepeatRule? tryParse(String? s) {
    if (s == null || s.isEmpty) return null;
    final t = s.trim().toLowerCase();
    if (t == 'daily') return RepeatRule(unit: RepeatUnit.day);
    if (t == 'yearly') return RepeatRule(unit: RepeatUnit.year);
    if (t == 'monthly') return RepeatRule(unit: RepeatUnit.month);
    if (t == 'weekly') return RepeatRule(unit: RepeatUnit.week);
    if (t.startsWith('weekly:')) {
      final days = _splitDays(t.substring('weekly:'.length));
      if (days == null) return null;
      return RepeatRule(unit: RepeatUnit.weekdays, weekdays: days);
    }
    if (t.startsWith('monthly:')) {
      final d = int.tryParse(t.substring('monthly:'.length));
      if (d == null || d < 1 || d > 31) return null;
      return RepeatRule(unit: RepeatUnit.month, dayOfMonth: d);
    }
    if (t.startsWith('every:')) {
      final parts = t.substring('every:'.length).split(':');
      if (parts.length != 2) return null;
      final count = int.tryParse(parts[0]);
      if (count == null || count < 1) return null;
      final unit = switch (parts[1]) {
        'day' => RepeatUnit.day,
        'week' => RepeatUnit.week,
        'month' => RepeatUnit.month,
        _ => null,
      };
      if (unit == null) return null;
      return RepeatRule(unit: unit, n: count);
    }
    return null;
  }

  String get serialized {
    switch (unit) {
      case RepeatUnit.day:
        return n == 1 ? 'daily' : 'every:$n:day';
      case RepeatUnit.week:
        return n == 1 ? 'weekly' : 'every:$n:week';
      case RepeatUnit.month:
        if (dayOfMonth != null && n == 1) return 'monthly:$dayOfMonth';
        if (n == 1) return 'monthly';
        return 'every:$n:month';
      case RepeatUnit.year:
        return n == 1 ? 'yearly' : 'every:$n:year';
      case RepeatUnit.weekdays:
        return 'weekly:${weekdays.map((d) => d.toString()).join(',')}';
    }
  }

  /// Parses `mon,wed,fri` / `mon and wed` style specs into 0=Sun..6=Sat.
  static List<int> parseWeekdayNames(String spec) {
    final days = _splitDays(spec);
    if (days == null) {
      throw FormatException('unparseable weekday list: $spec');
    }
    return days;
  }

  static List<int>? _splitDays(String spec) {
    final out = <int>[];
    for (final raw in
        spec.split(RegExp(r'\s*,\s*|\s+and\s+|\s+')).where((s) => s.isNotEmpty)) {
      int? day;
      // Try numeric first (0=Sun..6=Sat per our convention)
      final num = int.tryParse(raw);
      if (num != null && num >= 0 && num <= 6) {
        day = num;
      } else {
        day = switch (raw.toLowerCase()) {
          'sun' || 'sunday' => 0,
          'mon' || 'monday' => 1,
          'tue' || 'tues' || 'tuesday' => 2,
          'wed' || 'wednesday' => 3,
          'thu' || 'thurs' || 'thursday' => 4,
          'fri' || 'friday' => 5,
          'sat' || 'saturday' => 6,
          _ => null,
        };
      }
      if (day == null) return null;
      out.add(day);
    }
    return out.isEmpty ? null : out;
  }

  /// Next occurrence strictly after [from], preserving time-of-day
  /// (custom-weekday rules keep the day but take the day of the matched
  /// weekday at the same time as [from]).
  DateTime nextAfter(DateTime from) {
    switch (unit) {
      case RepeatUnit.day:
        return from.add(Duration(days: n));
      case RepeatUnit.week:
        return from.add(Duration(days: 7 * n));
      case RepeatUnit.year:
        final dayInFeb =
            DateTime(from.year + n, 2, 29).day == 29 ? 29 : 28;
        final day = from.month == 2 ? from.day > dayInFeb ? dayInFeb : from.day : from.day;
        return DateTime(
            from.year + n, from.month, day, from.hour, from.minute, from.second);
      case RepeatUnit.month:
        final targetDay = dayOfMonth ?? from.day;
        final totalMonths = (from.month - 1 + n) % 12;
        final year = from.year + ((from.month - 1 + n) ~/ 12);
        final month = totalMonths + 1;
        final daysInMonth = DateTime(year, month + 1, 0).day;
        final day = targetDay > daysInMonth ? daysInMonth : targetDay;
        return DateTime(year, month, day, from.hour, from.minute, from.second);
      case RepeatUnit.weekdays:
        // Strictly after [from]; scan up to 7 days ahead.
        for (var i = 1; i <= 7; i++) {
          final d = from.add(Duration(days: i));
          if (weekdays.contains(d.weekday % 7)) {
            return DateTime(d.year, d.month, d.day,
                from.hour, from.minute, from.second);
          }
        }
        throw StateError('repeat rule has no valid weekdays: $this');
    }
  }

  @override
  String toString() => serialized;
}
