/// Importer for plain text / Markdown files.
///
/// One non-empty line = one task. The shared NLP parser ([parseTaskInput])
/// is re-used, so `tomorrow 5pm`, `@list`, `#tag`, `!1..!3`, `daily`,
/// `every mon` all work in imported text files too.
///
/// Markdown list markers (`- `, `* `, `1. `) are stripped from the title.
library;

import 'package:uuid/uuid.dart';

import '../../core/nlp_parser.dart';
import '../repo/list_repo.dart';
import '../repo/task_repo.dart';
import 'types.dart';

/// Parses plain text / Markdown into [ImportParseResult].
///
/// Pure parsing — no I/O, no DB. Lines that fail to parse are counted in
/// [ImportParseResult.skippedCount] and reported via [ImportParseResult.warnings].
ImportParseResult parseTxtFile(String source) {
  final warnings = <String>[];
  final tasks = <ImportedTask>[];
  var skipped = 0;

  final lines = source.split(RegExp(r'\r?\n'));
  for (var i = 0; i < lines.length; i++) {
    final raw = _stripMarkdownMarker(lines[i]).trim();
    if (raw.isEmpty) continue;

    ParsedTask parsed;
    try {
      parsed = parseTaskInput(raw);
    } catch (e) {
      skipped++;
      warnings.add('Line ${i + 1} failed to parse: $e');
      continue;
    }
    if (parsed.title.isEmpty) {
      skipped++;
      warnings.add('Line ${i + 1} has no task title');
      continue;
    }

    tasks.add(ImportedTask(
      title: parsed.title,
      listName: parsed.listName,
      notes: parsed.notes,
      due: parsed.due,
      start: parsed.start,
      priority: parsed.priority ?? 0,
      tags: parsed.tags,
      repeatRule: parsed.isRecurring ? parsed.repeatRule : null,
    ));
  }

  // Unique source lists referenced by @list hints.
  final seen = <String>{};
  final lists = tasks
      .where((t) => t.listName != null)
      .map((t) => t.listName!)
      .where(seen.add)
      .map((name) => ImportedList(name: name))
      .toList();

  return ImportParseResult(
    lists: lists,
    tasks: tasks,
    parsedTasksCount: tasks.length,
    skippedCount: skipped,
    warnings: warnings,
    source: 'txt',
  );
}

String _stripMarkdownMarker(String line) {
  var s = line.trimLeft();
  // Bullet markers: "- ", "* ", "· "
  s = s.replaceFirst(RegExp(r'^[-*•]\s+'), '');
  // Ordered-list markers: "1. ", "2) "
  s = s.replaceFirst(RegExp(r'^\d+[.)]\s+'), '');
  // Heading markers: "## "
  s = s.replaceFirst(RegExp(r'^#{1,6}\s+'), '');
  return s;
}

// ---------------------------------------------------------------- importer ---

/// Applies a parsed plain-text file to local storage via the shared write
/// path. Lists referenced by `@list` hints are matched to existing lists or
/// created (when [createMissingLists] is true); tasks with no list go to the
/// user's first list as a fallback.
class TxtImporter {
  TxtImporter(this._lists, this._tasks);

  final ListRepo _lists;
  final TaskRepo _tasks;

  Future<ImportReport> import(
    String source, {
    bool createMissingLists = true,
    bool dedupe = true,
  }) async {
    final parsed = parseTxtFile(source);
    final existing = await _lists.all();
    final namesByKey = <String, String>{};
    for (final l in existing) {
      namesByKey[l.name.toLowerCase()] = l.id;
    }

    final resolvedLists = <String, String>{};
    var listsCreated = 0;
    for (final list in parsed.lists) {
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
        warnings.add('Duplicate: "${task.title}"');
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
        repeatRule: task.repeatRule,
        position: imported,
      );
      imported++;
    }

    if (imported == 0 && skipped == 0) {
      throw const FormatException('No tasks found in this text file');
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