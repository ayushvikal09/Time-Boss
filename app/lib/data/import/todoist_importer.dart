/// Importer for a Todoist "Export data" CSV.
///
/// Expected columns (order-tolerant, matched by header name):
/// project, section, name, content, due_string, priority, labels
///
/// Mapping:
/// - `project` + `section` → list name `"<project> / <section>"` (when a
///   section is present), else the project name. No section entity exists
///   locally, so sections fold into the list name (no data loss).
/// - `name` → title. `content` → notes.
/// - `due_string` → parsed by the shared NLP parser so relative forms work.
/// - `priority` 0..4 (Todoist) → 0..3 (ours, capped).
/// - `labels` → comma/space/pipe separated → tags (`#` stripped).
library;

import 'package:csv/csv.dart';
import 'package:uuid/uuid.dart';

import '../../core/nlp_parser.dart';
import '../repo/list_repo.dart';
import '../repo/task_repo.dart';
import 'types.dart';

/// Parses a Todoist CSV into [ImportParseResult].
///
/// Pure parsing — no I/O, no DB.
ImportParseResult parseTodoistCsv(String source) {
  final warnings = <String>[];
  final tasks = <ImportedTask>[];
  var skipped = 0;

  List<List<String>> rows;
  try {
    rows = const CsvToListConverter(allowInvalid: true).convert(source);
  } catch (e) {
    throw FormatException('Todoist CSV could not be parsed: $e');
  }
  if (rows.isEmpty) {
    throw const FormatException('Todoist CSV is empty');
  }

  final header = rows.first.map((h) => h.toString().trim().toLowerCase()).toList();
  final index = <String, int>{};
  for (var i = 0; i < header.length; i++) {
    final h = header[i];
    if (h.isNotEmpty) index.putIfAbsent(h, () => i);
  }

  int? colIdx(List<String> aliases) {
    for (final alias in aliases) {
      final i = index[alias];
      if (i != null) return i;
    }
    return null;
  }

  final projectCol = colIdx(['project', 'projects', 'project_name', 'list']);
  final sectionCol = colIdx(['section', 'sections', 'section_name']);
  final nameCol = colIdx(['name', 'content_name', 'task', 'title']);
  final contentCol = colIdx(['content', 'description', 'notes', 'note']);
  final dueCol = colIdx(['due_string', 'due', 'due_date', 'duedate']);
  final priorityCol = colIdx(['priority', 'prio']);
  final labelsCol = colIdx(['labels', 'label', 'tags', 'tag']);

  if (projectCol == null && nameCol == null) {
    throw const FormatException('Todoist CSV is missing required columns (project/name)');
  }

  String? cell(List<String> row, int? c) {
    if (c == null || c < 0 || c >= row.length) return null;
    final v = row[c].toString().trim();
    return v.isEmpty ? null : v;
  }

  for (var r = 1; r < rows.length; r++) {
    final row = rows[r].map((e) => e.toString()).toList();
    if (row.every((c) => c.trim().isEmpty)) continue;

    final name = cell(row, nameCol);
    if (name == null || name.isEmpty) {
      skipped++;
      warnings.add('Row $r has no name — skipped');
      continue;
    }

    final project = cell(row, projectCol) ?? 'Inbox';
    final section = cell(row, sectionCol);
    final listName = _listNameFor(project, section);

    final dueString = cell(row, dueCol);
    final content = cell(row, contentCol);
    final labels = _parseLabels(cell(row, labelsCol));
    final priority = _parsePriority(cell(row, priorityCol));

    // Re-use the NLP parser so relative due strings work.
    final parsed = dueString != null ? parseTaskInput(dueString) : null;

    tasks.add(ImportedTask(
      title: name,
      listName: listName,
      notes: content,
      due: parsed?.due,
      start: parsed?.start,
      priority: priority,
      tags: labels,
    ));
  }

  return ImportParseResult(
    lists: [],
    tasks: tasks,
    parsedTasksCount: tasks.length,
    skippedCount: skipped,
    warnings: warnings,
    source: 'todoist',
  );
}

String _listNameFor(String project, String? section) {
  final s = section?.trim();
  if (s == null || s.isEmpty) return project;
  return '$project / $s';
}

/// Todoist priority 0-4 (0 = no priority, 4 = urgent). Ours is 0-3.
int _parsePriority(String? raw) {
  if (raw == null || raw.isEmpty) return 0;
  final n = int.tryParse(raw);
  if (n == null) return 0;
  if (n <= 0) return 0;
  if (n >= 4) return 3;
  return n;
}

List<String> _parseLabels(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  final parts = raw
      .split(RegExp(r'[,;|\n]|\s+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .map((t) => t.startsWith('#') || t.startsWith('@')
          ? t.substring(1)
          : t)
      .toList();
  final seen = <String>{};
  return parts.where(seen.add).toList();
}

// ---------------------------------------------------------------- importer ---

/// Applies a parsed Todoist CSV to local storage via the shared write path.
class TodoistImporter {
  TodoistImporter(this._lists, this._tasks);

  final ListRepo _lists;
  final TaskRepo _tasks;

  Future<ImportReport> import(
    String source, {
    bool createMissingLists = true,
    bool dedupe = true,
  }) async {
    final parsed = parseTodoistCsv(source);
    final existing = await _lists.all();
    final namesByKey = <String, String>{};
    for (final l in existing) {
      namesByKey[l.name.toLowerCase()] = l.id;
    }

    final uniqueListNames = <String>{};
    for (final t in parsed.tasks) {
      if (t.listName != null) uniqueListNames.add(t.listName!);
    }

    final resolvedLists = <String, String>{};
    var listsCreated = 0;
    for (final name in uniqueListNames) {
      final key = name.toLowerCase();
      final existingId = namesByKey[key];
      if (existingId != null) {
        resolvedLists[key] = existingId;
        continue;
      }
      if (!createMissingLists) continue;
      final created = await _lists.create(name, id: _newId());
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
          '${task.tags.join(',')}';
      if (dedupe && seenKeys.contains(key)) {
        skipped++;
        warnings.add('Duplicate: "${task.title}" in "${task.listName}"');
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
        tags: task.tags,
        position: imported,
      );
      imported++;
    }

    if (imported == 0 && skipped == 0) {
      throw const FormatException('No tasks found in this Todoist CSV');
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