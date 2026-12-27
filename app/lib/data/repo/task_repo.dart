import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/merge.dart';
import '../../core/repeat_engine.dart';
import '../db/app_db.dart';
import '../models.dart';
import '../sync/outbox.dart';
import 'synced_repo.dart';

class TaskRepo extends SyncedRepo {
  TaskRepo(super.db, super.outbox, super.userId);

  @override
  String get entity => 'tasks';

  // ---------------- reads ----------------

  Future<List<TaskModel>> forList(String listId) async {
    final q = db.select(db.tasks)
      ..where((t) => t.listId.equals(listId) & t.userId.equals(userId))
      ..orderBy([
        (t) => OrderingTerm(expression: t.position),
        (t) => OrderingTerm(expression: t.id),
      ]);
    final rows = await q.get();
    return rows.map(TaskModel.fromDb).toList();
  }

  Future<List<TaskModel>> all({bool completed = false}) async {
    final q = db.select(db.tasks)..where((t) => t.userId.equals(userId));
    final rows = await q.get();
    return rows
        .where((m) => m.completed == completed)
        .map(TaskModel.fromDb)
        .toList();
  }

  Future<TaskModel?> get(String id) async {
    final q = db.select(db.tasks)
      ..where((t) => t.id.equals(id) & t.userId.equals(userId));
    final row = await q.getSingleOrNull();
    return row == null ? null : TaskModel.fromDb(row);
  }

  Future<List<TaskModel>> withDueOn(DateTime day) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day, 23, 59, 59);
    final q = db.select(db.tasks)
      ..where((t) =>
          t.userId.equals(userId) &
          t.due.isBetweenValues(start.toUtc(), end.toUtc()));
    return (await q.get()).map(TaskModel.fromDb).toList();
  }

  // ---------------- writes ----------------

  Future<TaskModel> create({
    String? listId,
    required String title,
    String? notes,
    DateTime? due,
    DateTime? start,
    int priority = 0,
    List<String> reminders = const [],
    List<Map<String, dynamic>> subtasks = const [],
    List<String> tags = const [],
    String? repeatRule,
    int position = 0,
    required String id,
  }) async {
    final now = nowUtc;
    final row = TasksCompanion(
      id: Value(id),
      userId: Value(userId),
      listId: Value(listId),
      title: Value(title),
      notes: Value(notes),
      due: Value(due?.toUtc()),
      start: Value(start?.toUtc()),
      remind: Value(jsonEncode(reminders)),
      priority: Value(priority),
      subtasks: Value(jsonEncode(subtasks)),
      tags: Value(jsonEncode(tags)),
      repeatRule: Value(repeatRule),
      completed: const Value(false),
      position: Value(position),
      updatedAt: Value(now),
    );
    await db.into(db.tasks).insert(row, mode: InsertMode.insertOrReplace);
    await outbox.enqueue(
      entity: entity,
      entityId: id,
      operation: 'upsert',
      payload: TaskModel(
        id: id,
        userId: userId,
        listId: listId,
        title: title,
        notes: notes,
        due: due,
        start: start,
        priority: priority,
        reminders: reminders,
        subtasks: subtasks,
        tags: tags,
        repeatRule: repeatRule,
        position: position,
        updatedAt: now,
      ).toSupabaseJson(),
    );
    return TaskModel(
      id: id,
      userId: userId,
      listId: listId,
      title: title,
      notes: notes,
      due: due,
      start: start,
      priority: priority,
      reminders: reminders,
      subtasks: subtasks,
      tags: tags,
      repeatRule: repeatRule,
      position: position,
      updatedAt: now,
    );
  }

  Future<TaskModel> update(TaskModel model,
      {
        String? title,
        String? notes,
        DateTime? due,
        DateTime? start,
        int? priority,
        List<String>? reminders,
        List<Map<String, dynamic>>? subtasks,
        List<String>? tags,
        String? repeatRule,
        bool? completed,
        String? listId,
      }) async {
    final now = nowUtc;
    final updated = TaskModel(
      id: model.id,
      userId: model.userId,
      listId: listId ?? model.listId,
      title: title ?? model.title,
      notes: notes ?? model.notes,
      due: due ?? model.due,
      start: start ?? model.start,
      priority: priority ?? model.priority,
      reminders: reminders ?? model.reminders,
      subtasks: subtasks ?? model.subtasks,
      tags: tags ?? model.tags,
      repeatRule: repeatRule ?? model.repeatRule,
      completed: completed ?? model.completed,
      completedAt: completed == true ? now : model.completedAt,
      position: model.position,
      updatedAt: now,
    );
    await db.into(db.tasks).insert(
      TasksCompanion(
        id: Value(updated.id),
        userId: Value(updated.userId),
        listId: Value(updated.listId),
        title: Value(updated.title),
        notes: Value(updated.notes),
        due: Value(updated.due?.toUtc()),
        start: Value(updated.start?.toUtc()),
        remind: Value(jsonEncode(updated.reminders)),
        priority: Value(updated.priority),
        subtasks: Value(jsonEncode(updated.subtasks)),
        tags: Value(jsonEncode(updated.tags)),
        repeatRule: Value(updated.repeatRule),
        completed: Value(updated.completed),
        completedAt: Value(updated.completedAt?.toUtc()),
        position: Value(updated.position),
        updatedAt: Value(now),
      ),
      mode: InsertMode.insertOrReplace,
    );
    await outbox.enqueue(
      entity: entity,
      entityId: updated.id,
      operation: 'upsert',
      payload: updated.toSupabaseJson(),
    );
    return updated;
  }

  /// Completes a task; recurring ones spawn the next occurrence instead of
  /// just flagging.
  Future<TaskModel> complete(TaskModel model) async {
    final rule = RepeatRule.tryParse(model.repeatRule);
    final now = nowUtc;
    if (rule != null && model.due != null) {
      final nextDue = rule.nextAfter(now);
      return update(model, due: nextDue, completed: false);
    }
    return update(model, completed: true);
  }

  Future<void> delete({required String id}) async {
    await (db.delete(db.tasks)..where((t) => t.id.equals(id))).go();
    await outbox.enqueue(
        entity: entity,
        entityId: id,
        operation: 'delete',
        payload: const {});
  }

  /// Moves the task's due date to [day], keeping its time-of-day.
  Future<TaskModel> reschedule(String id, DateTime day) async {
    final model = await get(id);
    if (model == null) throw StateError('task $id not found');
    final old = model.due;
    final newDue = old == null
        ? DateTime(day.year, day.month, day.day)
        : DateTime(
            day.year, day.month, day.day, old.hour, old.minute, old.second);
    return update(model, due: newDue);
  }

  // ---------------- remote merge ----------------

  /// Applies a realtime row with per-field LWW.
  Future<void> applyRemote(Map<String, dynamic> row) async {
    final now = DateTime.parse(row['updated_at'] as String);
    final existing = await get(row['id'] as String);
    if (existing == null) {
      await _insertRemote(row, now);
      return;
    }
    final localRow = <String, dynamic>{
      'id': existing.id,
      'user_id': existing.userId,
      'list_id': existing.listId,
      'title': existing.title,
      'notes': existing.notes,
      'due': existing.due?.toUtc().toIso8601String(),
      'start': existing.start?.toUtc().toIso8601String(),
      'remind': jsonEncode(existing.reminders),
      'priority': existing.priority,
      'subtasks': jsonEncode(existing.subtasks),
      'tags': jsonEncode(existing.tags),
      'repeat_rule': existing.repeatRule,
      'completed': existing.completed,
      'completed_at':
          existing.completedAt?.toUtc().toIso8601String(),
      'position': existing.position,
      'updated_at': existing.updatedAt.toUtc().toIso8601String(),
    };
    final merged = lwwMerge(
      localRow,
      remote: row,
      localUpdatedAt: existing.updatedAt.toUtc(),
      remoteUpdatedAt: now.toUtc(),
    );
    await _insertRemote(merged, now);
  }

  Future<void> _insertRemote(Map<String, dynamic> row, DateTime updatedAt) {
    final subtasks = decodeJsonbField(row['subtasks']);
    final tags = decodeJsonbField(row['tags']);
    final reminders = decodeJsonbField(row['remind']);
    return db.into(db.tasks).insert(
      TasksCompanion(
        id: Value(row['id'] as String),
        userId: Value(row['user_id'] as String),
        listId: Value(row['list_id'] as String?),
        title: Value(row['title'] as String),
        notes: Value(row['notes'] as String?),
        due: Value(_parseUtc(row['due'])),
        start: Value(_parseUtc(row['start'])),
        remind: Value(jsonEncode(reminders)),
        priority: Value((row['priority'] as num?)?.toInt() ?? 0),
        subtasks: Value(jsonEncode(subtasks)),
        tags: Value(jsonEncode(tags)),
        repeatRule: Value(row['repeat_rule'] as String?),
        completed: Value((row['completed'] as bool?) ?? false),
        completedAt: Value(_parseUtc(row['completed_at'])),
        position: Value((row['position'] as num?)?.toInt() ?? 0),
        updatedAt: Value(updatedAt),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }
}

DateTime? _parseUtc(Object? iso) =>
    iso == null ? null : DateTime.parse(iso as String).toUtc();

List<dynamic> decodeJsonbField(Object? raw) {
  if (raw == null) return const [];
  if (raw is List) return raw;
  final s = raw as String;
  if (s.isEmpty) return const [];
  final d = jsonDecode(s);
  return d is List ? d : const [];
}
