/// Importer for a TickTick "Export data" JSON file.
///
/// Expected shape (ticktick.com → Account → Export data):
/// ```json
/// {
///   "lists": [{"id":"l1","name":"Work","color":"#111","isArchived":false}],
///   "tasks": [
///     {
///       "id":"t1","content":"Buy milk","listId":"l1",
///       "dueDate":"2026-01-15","startTime":"09:00",
///       "reminders":["2026-01-15T09:00:00"],
///       "priority":3,"recurringRule":"daily",
///       "tags":["#errand"],
///       "checkItems":[{"title":"milk","checkItemStatus":true}]
///     }
///   ]
/// }
/// ```
///
/// Both `"content"` and `"title"` are accepted. Pure parsing (no DB writes)
/// is performed by [parseTickTickExport], then [TickTickImporter.apply]
/// writes via the repo write path (so rows sync via the outbox).
library;

import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../repo/list_repo.dart';
import '../repo/task_repo.dart';
import 'types.dart';

/// Parses a TickTick export JSON into [ImportParseResult].
///
/// Pure parsing — no I/O, no DB. Never throws on per-task problems:
/// malformed entries are counted in [ImportParseResult.skippedCount] and
/// reported via [ImportParseResult.warnings].
ImportParseResult parseTickTickExport(String jsonSource) {
  final warnings = <String>[];
  final rawLists = <ImportedList>[];
  final tasks = <ImportedTask>[];
  var skipped = 0;

  Map<String, dynamic> root;
  try {
    final decoded = jsonDecode(jsonSource);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('root is not a JSON object');
    }
    root = decoded;
  } on FormatException catch (e) {
    throw FormatException('TickTick export is not valid JSON: ${e.message}');
  }

  final rawListsField = root['lists'];
  if (rawListsField is List) {
    for (final item in rawListsField) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      rawLists.add(ImportedList(
        name: _string(map['name']) ?? _string(map['title']) ?? 'Imported',
        id: _string(map['id']),
        color: _string(map['color']),
        archived: _bool(map['isArchived'], map['archived']),
      ));
    }
  }

  final rawTasksField = root['tasks'];
  if (rawTasksField is! List) {
    throw const FormatException('TickTick export has no "tasks" array');
  }

  final seenIds = <String>{};
  for (var i = 0; i < rawTasksField.length; i++) {
    final raw = rawTasksField[i];
    if (raw is! Map) {
      skipped++;
      warnings.add('Skipped a non-object task entry (#$i)');
      continue;
    }
    final map = Map<String, dynamic>.from(raw);
    final sourceId = _string(map['id']) ?? 'tt-$i';

    if (!seenIds.add(sourceId)) {
      skipped++;
      warnings.add('Duplicate task id "$sourceId" — skipped');
      continue;
    }

    // TickTick spells it "content"; "title" is tolerated.
    final title = _string(map['content']) ?? _string(map['title']);
    if (title == null || title.trim().isEmpty) {
      skipped++;
      warnings.add('Skipped task "$sourceId" — empty title');
      continue;
    }

    final listName = _string(map['listName']) ??
        _string(map['list_name']) ??
        _listNameForListId(rawLists, _string(map['listId']) ?? _string(map['list_id']));

    final due = _parseDate(_string(map['dueDate']) ?? _string(map['due']));
    final start = _parseTime(_string(map['startTime']) ?? _string(map['start']));
    final priority = _int(map['priority']) ?? _int(map['priorityLevel']);

    final reminders = <String>[];
    if (map['reminders'] is List) {
      for (final r in map['reminders'] as List) {
        final iso = _string(r) ??
            _string(_mapValue(r, 'startTime') ?? _mapValue(r, 'time'));
        if (iso != null) reminders.add(iso);
      }
    }

    final tags = <String>[];
    if (map['tags'] is List) {
      for (final t in map['tags'] as List) {
        final tag = _string(t) ??
            _string(_mapValue(t, 'name') ?? _mapValue(t, 'tag'));
        if (tag != null && tag.isNotEmpty) tags.add(tag);
      }
    }

    // checkItems[] → our subtasks shape {id, title, completed}.
    final checkItems = <Map<String, dynamic>>[];
    if (map['checkItems'] is List) {
      for (final c in map['checkItems'] as List) {
        if (c is! Map) continue;
        final cm = Map<String, dynamic>.from(c);
        final checkTitle =
            _string(cm['title']) ?? _string(cm['content']) ?? '';
        if (checkTitle.isEmpty) continue;
        checkItems.add({
          'id': _string(cm['id']) ?? 'ci-${checkItems.length + 1}',
          'title': checkTitle,
          'completed': _bool(cm['checkItemStatus'], cm['completed']),
        });
      }
    }

    final repeatRule = _normalizeRepeat(_string(map['recurringRule']));
    final notes = _string(map['notes']) ?? _string(map['description']);

    tasks.add(ImportedTask(
      title: title.trim(),
      listName: listName,
      notes: notes,
      due: due,
      start: start,
      priority: priority ?? 0,
      reminders: reminders,
      tags: tags,
      checkItems: checkItems,
      repeatRule: repeatRule,
      completed: _bool(map['completed']),
    ));
  }

  return ImportParseResult(
    lists: rawLists,
    tasks: tasks,
    parsedTasksCount: tasks.length,
    skippedCount: skipped,
    warnings: warnings,
    source: 'ticktick',
  );
}

String? _listNameForListId(List<ImportedList> lists, String? listId) {
  if (listId == null) return null;
  for (final l in lists) {
    if (l.id == listId) return l.name;
  }
  return null;
}

/// Maps TickTick RRULE/legacy repeat text to our serialized forms.
String? _normalizeRepeat(String? rule) {
  if (rule == null || rule.trim().isEmpty) return null;
  final t = rule.trim();
  final lower = t.toLowerCase();
  if (lower == 'daily') return 'daily';
  if (lower == 'weekly') return 'weekly';
  if (lower == 'monthly') return 'monthly';
  if (lower == 'yearly') return 'yearly';
  if (t.startsWith('F=')) {
    // TickTick RRULE prefix (Korean weekday names).
    if (t.contains('일') || t.contains('매일')) return 'daily';
    if (t.contains('2W')) return 'every:2:week';
    for (final day in const ['월', '화', '수', '목', '금', '토']) {
      if (t.contains(day)) return 'weekly';
    }
  }
  // Unknown rule: keep raw; repeat_engine treats it as non-recurring.
  return t;
}

DateTime? _parseDate(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  final v = value.trim();
  final d = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(v);
  if (d != null) {
    try {
      return DateTime(int.parse(d.group(1)!), int.parse(d.group(2)!),
          int.parse(d.group(3)!));
    } on FormatException {
      return null;
    }
  }
  try {
    return DateTime.parse(v);
  } on FormatException {
    return null;
  }
}

DateTime? _parseTime(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  final v = value.trim();
  final hm = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?$').firstMatch(v);
  if (hm != null) {
    final h = int.parse(hm.group(1)!);
    final m = int.parse(hm.group(2)!);
    if (h < 24 && m < 60) return DateTime(2000, 1, 1, h, m);
    return null;
  }
  try {
    return DateTime.parse(v);
  } on FormatException {
    return null;
  }
}

String? _string(Object? value) {
  if (value is String) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  if (value != null) return value.toString().trim();
  return null;
}

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

bool _bool(Object? primary, [Object? fallback]) {
  final value = primary ?? fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final low = value.toLowerCase();
    if (low == 'true' || low == '1' || low == 'yes') return true;
    if (low == 'false' || low == '0' || low == 'no') return false;
  }
  return false;
}

dynamic _mapValue(Object? map, String key) =>
    map is Map ? map[key] : null;

// ---------------------------------------------------------------- importer ---

/// Applies a parsed TickTick export to local storage.
///
/// - Lists are matched by name to existing lists (case-insensitive);
///   unknown names get a new list unless [createMissingLists] is false.
/// - Tasks are inserted through [TaskRepo.create], so each row is enqueued
///   to the outbox and pushed to Supabase by the sync engine.
/// - [dedupe] skips tasks identical to a previously imported task.
class TickTickImporter {
  TickTickImporter(this._lists, this._tasks);

  final ListRepo _lists;
  final TaskRepo _tasks;

  Future<ImportReport> import(
    String source, {
    bool createMissingLists = true,
    bool dedupe = true,
  }) async {
    final parsed = parseTickTickExport(source);
    final existing = await _lists.all();
    final namesByKey = <String, String>{};
    for (final list in existing) {
      namesByKey[list.name.toLowerCase()] = list.id;
    }

    final resolvedLists = <String, String>{};
    var listsCreated = 0;
    for (final list in parsed.lists) {
      if (list.archived) continue;
      final key = list.name.toLowerCase();
      final existingId = namesByKey[key];
      if (existingId != null) {
        resolvedLists[key] = existingId;
        continue;
      }
      if (!createMissingLists) continue;
      final created = await _lists.create(list.name, id: _newId());
      resolvedLists[key] = created.id;
      namesByKey[key] = created.id;
      listsCreated++;
    }

    final fallbackId = existing.isNotEmpty ? existing.first.id : null;

    var imported = 0;
    var skipped = parsed.skippedCount;
    final warnings = <String>[...parsed.warnings];
    final seenKeys = <String>{};

    for (final task in parsed.tasks) {
      final key = '${task.listName?.toLowerCase() ?? ''}|'
          '${task.title.toLowerCase()}|'
          '${task.due?.toIso8601String() ?? ''}|'
          '${task.start?.toIso8601String() ?? ''}';
      if (dedupe && seenKeys.contains(key)) {
        skipped++;
        warnings.add('Duplicate of an earlier imported task: "${task.title}"');
        continue;
      }
      seenKeys.add(key);

      String? listId;
      if (task.listName != null && task.listName!.isNotEmpty) {
        listId = resolvedLists[task.listName!.toLowerCase()] ?? fallbackId;
      } else {
        listId = fallbackId;
      }

      await _tasks.create(
        id: _newId(),
        listId: listId,
        title: task.title,
        notes: task.notes,
        due: task.due,
        start: task.start,
        priority: task.priority,
        reminders: task.reminders,
        subtasks: task.checkItems,
        tags: task.tags,
        repeatRule: task.repeatRule,
        position: imported,
      );
      imported++;
    }

    if (imported == 0 && skipped == 0) {
      throw const FormatException('No tasks found in this TickTick export');
    }

    return ImportReport(
      source: parsed.source,
      listsCreated: listsCreated,
      tasksImported: imported,
      tasksSkipped: skipped,
      warnings: warnings,
    );
  }

  static String _newId() => const Uuid().v4();
}