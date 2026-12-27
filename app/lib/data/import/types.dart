/// Shared value types for the importers (parse results + write reports).
library;

import 'package:uuid/uuid.dart';

import '../repo/list_repo.dart';
import '../repo/task_repo.dart';

/// Result of a completed import operation.
class ImportReport {
  ImportReport({
    required this.source,
    required this.listsCreated,
    required this.tasksImported,
    required this.tasksSkipped,
    this.warnings = const [],
  });

  /// 'ticktick' | 'todoist' | 'todo' | 'txt'
  final String source;
  final int listsCreated;
  final int tasksImported;
  final int tasksSkipped;
  final List<String> warnings;

  int get totalTasks => tasksImported + tasksSkipped;
}

/// Normalised task extracted by any importer.
class ImportedTask {
  ImportedTask({
    required this.title,
    this.listName,
    this.notes,
    this.due,
    this.start,
    this.priority = 0,
    this.reminders = const [],
    this.tags = const [],
    this.checkItems = const [],
    this.repeatRule,
    this.completed = false,
  });

  final String title;
  final String? listName;
  final String? notes;
  final DateTime? due;
  final DateTime? start;
  final int priority;
  final List<String> reminders;
  final List<String> tags;
  final List<Map<String, dynamic>> checkItems;
  final String? repeatRule;
  final bool completed;
}

/// Normalised list extracted by any importer.
class ImportedList {
  ImportedList({required this.name, this.id, this.color, this.archived = false});

  final String name;
  final String? id;
  final String? color;
  final bool archived;
}

/// Result of parsing an import file (abstract type for all importers).
class ImportParseResult {
  ImportParseResult({
    required this.lists,
    required this.tasks,
    required this.parsedTasksCount,
    required this.skippedCount,
    required this.warnings,
    required this.source,
  });

  final List<ImportedList> lists;
  final List<ImportedTask> tasks;
  final int parsedTasksCount;
  final int skippedCount;
  final List<String> warnings;
  final String source;
}

/// Helper to apply imported tasks to the database.
///
/// Lists are matched by name to existing (case-insensitive). Unknown lists
/// are created when [createMissingLists] is true; otherwise tasks are assigned
/// to the first available list as a fallback.
///
/// Returns [ImportReport] with counts for the dry-run summary.
Future<ImportReport> applyImportedTasks({
  required ListRepo listRepo,
  required TaskRepo taskRepo,
  required List<ImportedTask> tasks,
  List<ImportedList> sourceLists = const [],
  bool createMissingLists = true,
  bool dedupe = true,
}) async {
  final existing = await listRepo.all();
  final byKey = <String, String>{};
  for (final l in existing) {
    byKey[l.name.toLowerCase()] = l.id;
  }

  final listIds = <String, String>{};
  var listsCreated = 0;

  for (final list in sourceLists) {
    if (list.archived) continue;
    final key = list.name.toLowerCase();
    final existingId = byKey[key];
    if (existingId != null) {
      listIds[key] = existingId;
      continue;
    }
    if (!createMissingLists) continue;
    final created = await listRepo.create(list.name, id: _newId());
    listIds[key] = created.id;
    byKey[key] = created.id;
    listsCreated++;
  }

  final fallbackId = existing.isNotEmpty ? existing.first.id : null;

  var imported = 0;
  var skipped = 0;
  final warnings = <String>[];
  final seen = <String>{};

  for (final task in tasks) {
    final key = '${task.listName?.toLowerCase() ?? ''}|'
        '${task.title.toLowerCase()}|'
        '${task.due?.toIso8601String() ?? ''}|'
        '${task.start?.toIso8601String() ?? ''}';

    if (dedupe && seen.contains(key)) {
      skipped++;
      warnings.add('Duplicate: "${task.title}"');
      continue;
    }
    seen.add(key);

    String? listId;
    if (task.listName != null && task.listName!.isNotEmpty) {
      listId = listIds[task.listName!.toLowerCase()];
      if (listId == null && !createMissingLists) {
        // Fall back
        listId = fallbackId;
      }
    } else {
      listId = fallbackId;
    }

    if (listId == null && createMissingLists && task.listName != null) {
      final created = await listRepo.create(task.listName!, id: _newId());
      listId = created.id;
    }

    await taskRepo.create(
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

  return ImportReport(
    source: 'imported',
    listsCreated: listsCreated,
    tasksImported: imported,
    tasksSkipped: skipped,
    warnings: warnings,
  );
}

String _newId() => const Uuid().v4();