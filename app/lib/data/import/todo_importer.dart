/// Importer for a Microsoft To Do CSV export.
///
/// To Do web → Settings → Export produces a CSV with columns:
/// Account Name, Folder Name, List Name, Task Name, Notes, Status,
/// Due Date, Due Time, Reminder, Tags.
///
/// Mapping:
/// - Folder Name + List Name → local list name (joined `"Folder / List"`).
/// - Task Name → title. Notes → notes.
/// - Due Date + Due Time → parsed via the shared NLP parser.
/// - Tags → our tags with `#` stripped.
library;

import 'package:csv/csv.dart';
import 'package:uuid/uuid.dart';

import '../../core/nlp_parser.dart';
import '../repo/list_repo.dart';
import '../repo/task_repo.dart';
import 'types.dart';

/// Parses a To Do CSV into [ImportParseResult].
///
/// Pure parsing — no I/O, no DB.
ImportParseResult parseToDoCsv(String source) {
  final warnings = <String>[];
  final tasks = <ImportedTask>[];
  var skipped = 0;

  List<List<String>> rows;
  try {
    rows = const CsvToListConverter(allowInvalid: true).convert(source);
  } catch (e) {
    throw FormatException('To Do CSV could not be parsed: $e');
  }
  if (rows.isEmpty) {
    throw const FormatException('To Do CSV is empty');
  }

  final header =
      rows.first.map((h) => h.toString().trim().toLowerCase()).toList();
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

  final folderIdx = colIdx(['folder name', 'folder']);
  final listIdx = colIdx(['list name', 'list']);
  final nameIdx = colIdx(['task name', 'task', 'todo', 'name']);
  final notesIdx = colIdx(['notes', 'note']);
  final dueIdx = colIdx(['due date', 'due', 'due_date']);
  final timeIdx = colIdx(['due time', 'time', 'due_time']);
  final tagsIdx = colIdx(['tags', 'tag']);

  if (nameIdx == null) {
    throw const FormatException('To Do CSV is missing required column (task name)');
  }

  String? cell(List<String> row, int? c) {
    if (c == null || c < 0 || c >= row.length) return null;
    final v = row[c].toString().trim();
    return v.isEmpty ? null : v;
  }

  for (var r = 1; r < rows.length; r++) {
    final row = rows[r].map((e) => e.toString()).toList();
    if (row.length <= nameIdx) {
      skipped++;
      warnings.add('Row $r: missing columns — skipped');
      continue;
    }

    final name = cell(row, nameIdx);
    if (name == null || name.isEmpty) {
      skipped++;
      warnings.add('Row $r: empty task name — skipped');
      continue;
    }

    final folder = cell(row, folderIdx);
    final listPart = cell(row, listIdx);
    final listName = folder == null
        ? (listPart ?? 'Inbox')
        : '$folder / ${listPart ?? ''}'.trimRight();

    final notes = cell(row, notesIdx);

    final dueParts = <String>[
      if (cell(row, dueIdx) != null && cell(row, dueIdx)!.isNotEmpty)
        cell(row, dueIdx)!,
      if (cell(row, timeIdx) != null && cell(row, timeIdx)!.isNotEmpty)
        cell(row, timeIdx)!,
    ];
    final dueString = dueParts.isEmpty ? null : dueParts.join(' ');

    final parsed = dueString != null ? parseTaskInput(dueString) : null;

    tasks.add(ImportedTask(
      title: name,
      listName: listName.isEmpty ? null : listName,
      notes: notes,
      due: parsed?.due,
      start: parsed?.start,
      priority: 0,
      tags: _cleanTags(cell(row, tagsIdx)),
    ));
  }

  return ImportParseResult(
    lists: [],
    tasks: tasks,
    parsedTasksCount: tasks.length,
    skippedCount: skipped,
    warnings: warnings,
    source: 'todo',
  );
}

List<String> _cleanTags(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  final parts = raw
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .map((t) => t.startsWith('#') ? t.substring(1) : t)
      .toList();
  final seen = <String>{};
  return parts.where(seen.add).toList();
}

// ---------------------------------------------------------------- importer ---

/// Applies a parsed To Do CSV to local storage via the shared write path.
class ToDoImporter {
  ToDoImporter(this._lists, this._tasks);

  final ListRepo _lists;
  final TaskRepo _tasks;

  Future<ImportReport> import(
    String source, {
    bool createMissingLists = true,
    bool dedupe = true,
  }) async {
    final parsed = parseToDoCsv(source);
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
      throw const FormatException('No tasks found in this To Do export');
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