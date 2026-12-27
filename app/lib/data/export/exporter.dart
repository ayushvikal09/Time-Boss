/// Exporter for our data → JSON and CSV shapes.
///
/// JSON mirrors TickTick's export shape so round-trips work. CSV mirrors the
/// most common TickTick CSV layout.
library;

import 'dart:convert';

import 'package:csv/csv.dart';

import '../db/app_db.dart';
import '../models.dart';
import '../repo/list_repo.dart';
import '../repo/task_repo.dart';
import '../sync/outbox.dart';

/// Exports all tasks and lists as JSON mirroring TickTick's export shape.
///
/// By default exports the on-disk DB; pass repos to use a specific in-memory
/// DB (e.g. in tests).
Future<String> exportJson({
  required AppDb db,
  required String userId,
  SyncOutbox? outbox,
}) async {
  final listRepo = ListRepo(db, outbox ?? _dummyOutbox(db), userId);
  final taskRepo = TaskRepo(db, outbox ?? _dummyOutbox(db), userId);

  final lists = await listRepo.all();
  final allTasks = await taskRepo.all(completed: false);

  // Build lists map keyed by list name with their tasks embedded.
  final listsMap = <String, dynamic>{};
  for (final list in lists) {
    final tasksForList = allTasks.where((t) => t.listId == list.id).toList();
    listsMap[list.name] = {
      'id': list.id,
      'name': list.name,
      'color': list.color,
      'isArchived': list.archived,
      'tasks': tasksForList.map(taskModelToJson).toList(),
    };
  }

  final export = {
    'lists': listsMap.values.toList(),
    'tasks': allTasks.map(taskModelToJson).toList(),
  };

  return jsonEncode(export);
}

/// Converts a [TaskModel] to the TickTick JSON task shape (content/title).
Map<String, dynamic> taskModelToJson(TaskModel model) {
  return {
    'id': model.id,
    'content': model.title,
    'title': model.title,
    'listId': model.listId,
    'dueDate': model.due != null
        ? '${model.due!.year}-${model.due!.month.toString().padLeft(2, '0')}-${model.due!.day.toString().padLeft(2, '0')}'
        : null,
    'startTime': model.start != null
        ? '${model.start!.hour.toString().padLeft(2, '0')}:${model.start!.minute.toString().padLeft(2, '0')}'
        : null,
    'reminders': model.reminders,
    'priority': model.priority,
    'recurringRule': model.repeatRule,
    'tags': model.tags,
    'checkItems': model.subtasks
        .map((s) => {
              'title': s['title'],
              'checkItemStatus': s['completed'],
            })
        .toList(),
    'notes': model.notes,
    'completed': model.completed,
    'description': model.notes,
  };
}

/// Exports all tasks as CSV. Column order matches the importer's expectation:
/// project, section, name, content, dueDate, startTime, priority, tags, checkItems.
Future<String> exportCsv({
  required AppDb db,
  required String userId,
  SyncOutbox? outbox,
}) async {
  final taskRepo = TaskRepo(db, outbox ?? _dummyOutbox(db), userId);

  final tasks = await taskRepo.all(completed: false);

  final columnNames = [
    'project',
    'section',
    'name',
    'content',
    'dueDate',
    'startTime',
    'priority',
    'tags',
    'checkItems',
  ];

  final rows = <List<String>>[columnNames];
  for (final task in tasks) {
    rows.add(taskModelToCsvRow(task));
  }

  return const ListToCsvConverter().convert(rows);
}

List<String> taskModelToCsvRow(TaskModel model) {
  final tagsStr = model.tags.join(',');
  final checkItemsStr = model.subtasks
      .map((s) => '${s['title']}:${s['completed'] ? '1' : '0'}')
      .join(';');

  final dueDate = model.due != null
      ? '${model.due!.year}-${model.due!.month.toString().padLeft(2, '0')}-${model.due!.day.toString().padLeft(2, '0')}'
      : '';
  final startTime = model.start != null
      ? '${model.start!.hour.toString().padLeft(2, '0')}:${model.start!.minute.toString().padLeft(2, '0')}'
      : '';

  return [
    '', // project (folded into list name by importers)
    '', // section
    model.title,
    model.title,
    dueDate,
    startTime,
    model.priority.toString(),
    tagsStr,
    checkItemsStr,
  ];
}

/// A no-op [SyncOutbox] used by export paths that don't need sync writes.
SyncOutbox _dummyOutbox(AppDb db) {
  return SyncOutbox(db, (entity, id, operation, payload) async {});
}