/// Quick-add NLP parser (TickTick-style), hand-rolled and unit-tested.
///
/// Understands, in any order:
/// - dates: `today`, `tomorrow`, `in 2 days`, `next friday`, `friday`,
///   `15 jan`, `jan 15`, `2026-01-15`
/// - times: `5pm`, `5:30am`, `17:30`
/// - repeats: `daily`, `weekly`, `monthly`, `yearly`, `every 2 days`,
///   `every mon`, `every mon wed fri`, `every 3 weeks`
/// - `start: 10am` / `start: tomorrow 9am` — task start time
/// - list: `@work`   tags: `#health` (repeatable)   priority: `!1`..`!3`
/// - `notes: ...` — the rest of the line becomes notes
///
/// Everything else is the title.
library;

import 'repeat_engine.dart';

class ParsedTask {
  const ParsedTask({
    required this.title,
    this.listName,
    this.tags = const [],
    this.priority,
    this.due,
    this.start,
    this.repeatRule,
    this.notes,
  });

  final String title;
  final String? listName;
  final List<String> tags;
  final int? priority;
  final DateTime? due;
  final DateTime? start;
  final String? repeatRule; // serialized [RepeatRule] form
  final String? notes;

  bool get isRecurring => repeatRule != null;
}

const _monthNames = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun',
  'jul', 'aug', 'sep', 'oct', 'nov', 'dec'
];

const _weekdayNames = [
  'sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'
]; // index 0 = Sunday

int _weekdayIndex(String name) {
  final low = name.toLowerCase();
  // Valid weekday tokens: abbreviations (sun, mon, ...) and full names
  const validTokens = {
    'sun': 0, 'sunday': 0,
    'mon': 1, 'monday': 1,
    'tue': 2, 'tues': 2, 'tuesday': 2,
    'wed': 3, 'wednesday': 3,
    'thu': 4, 'thurs': 4, 'thursday': 4,
    'fri': 5, 'friday': 5,
    'sat': 6, 'saturday': 6,
  };
  if (validTokens.containsKey(low)) return validTokens[low]!;
  // Handle abbreviations: must be exactly 3 letters or followed by a non-letter
  for (var i = 0; i < _weekdayNames.length; i++) {
    final prefix = _weekdayNames[i];
    if (low.startsWith(prefix) && (low.length == 3 ||
        !RegExp(r'[a-z]').hasMatch(low[3]))) return i;
  }
  return -1;
}

int _monthIndex(String name) {
  final low = name.toLowerCase();
  if (low.length < 3) return -1;
  for (var i = 0; i < _monthNames.length; i++) {
    if (_monthNames[i] == low.substring(0, 3)) return i;
  }
  return -1;
}

/// Minutes from midnight, or null if [token] is not a time.
int? _parseTimeMinutes(String token) {
  final low = token.toLowerCase();
  final hmpm = RegExp(r'^(\d{1,2})(?::(\d{2}))?(am|pm)$').firstMatch(low);
  if (hmpm != null) {
    var h = int.parse(hmpm.group(1)!);
    final m = hmpm.group(2) == null ? 0 : int.parse(hmpm.group(2)!);
    switch (hmpm.group(3)) {
      case 'pm':
        if (h < 12) h += 12;
      case 'am':
        if (h == 12) h = 0;
    }
    if (h < 24 && m < 60) return h * 60 + m;
    return null;
  }
  final hms = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(low);
  if (hms != null) {
    final h = int.parse(hms.group(1)!);
    final m = int.parse(hms.group(2)!);
    if (h < 24 && m < 60) return h * 60 + m;
  }
  return null;
}

DateTime _atTime(DateTime base, int minutes) =>
    DateTime(base.year, base.month, base.day, minutes ~/ 60, minutes % 60);

/// Parses [raw] relative to [now] (injectable for tests).
ParsedTask parseTaskInput(String raw, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final tokens =
      raw.trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

  final titleParts = <String>[];
  final tagList = <String>[];
  String? listName;
  int? priority;
  String? notes;
  String? repeatRule;
  DateTime? dueDate; // explicit calendar date, no time part
  int? dueTime; // minutes; only meaningful with a date or for the roll rule
  DateTime? start;

  var i = 0;
  while (i < tokens.length) {
    final token = tokens[i];
    final low = token.toLowerCase();

    // ---- structural tokens ----
    if (token.startsWith('#') && token.length > 1) {
      tagList.add(token);
      i++;
      continue;
    }
    if (token.startsWith('@') && token.length > 1) {
      listName ??= token.substring(1);
      i++;
      continue;
    }
    if (RegExp(r'^!\d$').hasMatch(low)) {
      priority = int.parse(low.substring(1));
      i++;
      continue;
    }
    if (low == 'notes:' || low == 'note:') {
      notes = tokens.sublist(i + 1).join(' ');
      break;
    }
    if (low == 'start:') {
      var j = i + 1;
      DateTime? sBase =
          DateTime(reference.year, reference.month, reference.day);
      if (j < tokens.length) {
        switch (tokens[j].toLowerCase()) {
          case 'today':
            j++;
            break;
          case 'tomorrow':
            sBase = sBase.add(const Duration(days: 1));
            j++;
            break;
        }
        final n = int.tryParse(tokens.length > j ? tokens[j] : '');
        if (n != null && j + 1 < tokens.length &&
            _monthIndex(tokens[j + 1]) >= 0) {
          final m = _monthIndex(tokens[j + 1]);
          sBase = DateTime(reference.year, m + 1, n);
          j += 2;
        }
        if (j < tokens.length) {
          final minutes = _parseTimeMinutes(tokens[j]);
          if (minutes != null) {
            start = _atTime(sBase, minutes);
            j++;
          }
        }
      }
      i = j;
      continue;
    }

    // ---- repeats ----
    if (low == 'daily' || low == 'weekly' || low == 'monthly' ||
        low == 'yearly') {
      repeatRule = low;
      i++;
      continue;
    }
    if (low == 'every') {
      var j = i + 1;
      String? r;
      if (j < tokens.length) {
        final n = int.tryParse(tokens[j]);
        if (n != null && j + 1 < tokens.length) {
          switch (tokens[j + 1].toLowerCase()) {
            case 'day' || 'days':
              r = n == 1 ? 'daily' : 'every:$n:day';
            case 'week' || 'weeks':
              r = n == 1 ? 'weekly' : 'every:$n:week';
            case 'month' || 'months':
              r = 'every:$n:month';
            case 'year' || 'years':
              r = n == 1 ? 'yearly' : 'every:$n:year';
          }
          if (r != null) j += 2;
        } else if (_weekdayIndex(tokens[j]) >= 0) {
          final days = <int>{_weekdayIndex(tokens[j])};
          j++;
          while (j < tokens.length && _weekdayIndex(tokens[j]) >= 0) {
            days.add(_weekdayIndex(tokens[j]));
            j++;
          }
          r =
              RepeatRule(unit: RepeatUnit.weekdays, weekdays: days.toList())
                  .serialized;
        } else {
          final tj = tokens[j].toLowerCase();
          if (tj == 'day') {
            r = 'daily';
            j++;
          } else if (tj == 'week' || tj == 'weekly') {
            r = 'weekly';
            j++;
          } else if (tj == 'month' || tj == 'monthly') {
            r = 'monthly';
            j++;
          } else if (tj == 'year' || tj == 'yearly') {
            r = 'yearly';
            j++;
          }
        }
      }
      repeatRule = r ?? repeatRule;
      i = j;
      continue;
    }

    // ---- dates ----
    if (low == 'today') {
      dueDate = DateTime(reference.year, reference.month, reference.day);
      i++;
      continue;
    }
    if (low == 'tomorrow') {
      dueDate =
          DateTime(reference.year, reference.month, reference.day + 1);
      i++;
      continue;
    }
    if (low == 'in' && i + 2 < tokens.length) {
      final n = int.tryParse(tokens[i + 1]);
      if (n != null) {
        switch (tokens[i + 2].toLowerCase()) {
          case 'day' || 'days':
            dueDate =
                DateTime(reference.year, reference.month, reference.day + n);
            i += 3;
            continue;
          case 'week' || 'weeks':
            dueDate =
                DateTime(reference.year, reference.month, reference.day + 7 * n);
            i += 3;
            continue;
          case 'month' || 'months':
            dueDate =
                DateTime(reference.year, reference.month + n, reference.day);
            i += 3;
            continue;
        }
      }
      i++;
      continue;
    }
    if (low == 'next' && i + 1 < tokens.length) {
      final wd = _weekdayIndex(tokens[i + 1]);
      if (wd >= 0) {
        final currentWeekday = reference.weekday % 7; // 0=Sun
        var delta = (wd - currentWeekday + 7) % 7;
        if (delta == 0) delta = 7;
        dueDate =
            DateTime(reference.year, reference.month, reference.day + delta);
        i += 2;
        continue;
      }
      i++;
      continue;
    }
    {
      final wd = _weekdayIndex(low);
      if (wd >= 0) {
        final currentWeekday = reference.weekday % 7; // 0=Sun
        var delta = (wd - currentWeekday + 7) % 7;
        if (delta == 0) delta = 7;
        dueDate =
            DateTime(reference.year, reference.month, reference.day + delta);
        i++;
        continue;
      }
    }
    if (RegExp(r'^\d{4}-\d{1,2}-\d{1,2}$').hasMatch(low)) {
      final parts = low.split('-');
      dueDate = DateTime(int.parse(parts[0]), int.parse(parts[1]),
          int.parse(parts[2]));
      i++;
      continue;
    }
    {
      // "15 jan"
      final dayNum = int.tryParse(low);
      if (dayNum != null && i + 1 < tokens.length &&
          _monthIndex(tokens[i + 1]) >= 0) {
        final m = _monthIndex(tokens[i + 1]);
        var year = reference.year;
        final refStart =
            DateTime(reference.year, reference.month, reference.day);
        if (DateTime(year, m + 1, dayNum).isBefore(refStart)) year++;
        dueDate = DateTime(year, m + 1, dayNum);
        i += 2;
        continue;
      }
      // "jan 15"
      final m = _monthIndex(low);
      if (m >= 0 && i + 1 < tokens.length) {
        final day = int.tryParse(tokens[i + 1]);
        if (day != null && day >= 1 && day <= 31) {
          var year = reference.year;
          final refStart =
              DateTime(reference.year, reference.month, reference.day);
          if (DateTime(year, m + 1, day).isBefore(refStart)) year++;
          dueDate = DateTime(year, m + 1, day);
          i += 2;
          continue;
        }
      }
    }

    // ---- times ----
    {
      final minutes = _parseTimeMinutes(low);
      if (minutes != null) {
        dueTime = minutes;
        i++;
        continue;
      }
    }

    titleParts.add(token);
    i++;
  }

  // Resolve the due datetime.
  DateTime? due;
  if (dueTime != null) {
    final base = dueDate ??
        DateTime(reference.year, reference.month, reference.day);
    due = _atTime(base, dueTime!);
    // Bare time already in the past today rolls to tomorrow.
    if (dueDate == null && due!.isBefore(reference)) {
      due = due!.add(const Duration(days: 1));
    }
  } else if (dueDate != null) {
    due = dueDate;
  }

  return ParsedTask(
    title: titleParts.join(' ').trim(),
    listName: listName,
    tags: tagList,
    priority: priority,
    due: due,
    start: start,
    repeatRule: repeatRule,
    notes: (notes == null || notes.isEmpty) ? null : notes,
  );
}
