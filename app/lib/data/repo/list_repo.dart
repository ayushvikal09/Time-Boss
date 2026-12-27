import 'package:drift/drift.dart';

import '../../core/merge.dart';
import '../db/app_db.dart';
import '../models.dart';
import '../sync/outbox.dart';
import 'synced_repo.dart';

class ListRepo extends SyncedRepo {
  ListRepo(super.db, super.outbox, super.userId);

  @override
  String get entity => 'lists';

  Future<List<ListModel>> all({bool includeArchived = false}) async {
    final q = db.select(db.taskLists)
      ..where((t) =>
          t.userId.equals(userId) &
          (includeArchived
              ? t.userId.equals(userId)
              : t.isArchived.isFalse()))
      ..orderBy([(t) => OrderingTerm(expression: t.position)]);
    return (await q.get()).map(ListModel.fromDb).toList();
  }

  Future<ListModel> create(String name,
      {int color = 0, int position = 0, String id}) async {
    final now = nowUtc;
    await db.into(db.taskLists).insert(TaskListsCompanion(
      id: Value(id),
      userId: Value(userId),
      name: Value(name),
      color: Value(color),
      position: Value(position),
      updatedAt: Value(now),
    ));
    await outbox.enqueue(
      entity: entity,
      entityId: id,
      operation: 'upsert',
      payload: ListModel(
        id: id,
        userId: userId,
        name: name,
        color: color,
        position: position,
        updatedAt: now,
      ).toSupabaseJson(),
    );
    return ListModel(
        id: id,
        userId: userId,
        name: name,
        color: color,
        position: position,
        updatedAt: now);
  }

  Future<ListModel> rename(String id, String name, {int? color}) async {
    final row = await db.select(db.taskLists)
        .where((t) => t.id.equals(id))
        .getSingleOrNull();
    if (row == null) throw StateError('list $id not found');
    final now = nowUtc;
    await (db.update(db.taskLists)
          ..where((t) => t.id.equals(id)))
        .write(TaskListsCompanion(
      name: Value(name),
      color: color == null ? const Value.absent() : Value(color),
      updatedAt: Value(now),
    ));
    await outbox.enqueue(
      entity: entity,
      entityId: id,
      operation: 'upsert',
      payload: ListModel(
        id: id,
        userId: userId,
        name: name,
        color: color ?? row.color,
        position: row.position,
        archived: row.isArchived,
        status: row.status,
        updatedAt: now,
      ).toSupabaseJson(),
    );
    return ListModel(
      id: id,
      userId: userId,
      name: name,
      color: color ?? row.color,
      status: row.status,
      position: row.position,
      archived: row.isArchived,
      updatedAt: now,
    );
  }

  Future<void> archive(String id, bool archived) async {
    final now = nowUtc;
    await (db.update(db.taskLists)..where((t) => t.id.equals(id)))
        .write(TaskListsCompanion(isArchived: Value(archived), updatedAt: Value(now)));
    await outbox.enqueue(
      entity: entity,
      entityId: id,
      operation: 'upsert',
      payload: <String, dynamic>{'id': id, 'is_archived': archived, 'updated_at': now.toIso8601String()},
    );
  }

  Future<void> delete(String id) async {
    await (db.delete(db.taskLists)..where((t) => t.id.equals(id))).commit();
    await outbox.enqueue(
        entity: entity, entityId: id, operation: 'delete', payload: const {});
  }

  Future<void> applyRemote(Map<String, dynamic> row) async {
    final now = DateTime.parse(row['updated_at'] as String).toUtc();
    final existing = await db
        .select(db.taskLists)
        .where((t) => t.id.equals(row['id'] as String))
        .getSingleOrNull();
    if (existing == null) {
      await _writeRemote(row, now);
      return;
    }
    final local = <String, dynamic>{
      'id': existing.id,
      'user_id': existing.userId,
      'name': existing.name,
      'color': existing.color,
      'status': existing.status,
      'position': existing.position,
      'is_archived': existing.isArchived,
      'updated_at': existing.updatedAt.toUtc().toIso8601String(),
    };
    final merged = lwwMerge(
      local,
      remote: row,
      localUpdatedAt: existing.updatedAt.toUtc(),
      remoteUpdatedAt: now,
    );
    await _writeRemote(merged, now);
  }

  Future<void> _writeRemote(Map<String, dynamic> row, DateTime updatedAt) {
    return db.into(db.taskLists).insert(TaskListsCompanion(
      id: Value(row['id'] as String),
      userId: Value(row['user_id'] as String),
      name: Value(row['name'] as String),
      color: Value((row['color'] as num?)?.toInt() ?? 0),
      status: Value(row['status'] as String? ?? 'todo'),
      position: Value((row['position'] as num?)?.toInt() ?? 0),
      isArchived: Value((row['is_archived'] as bool?) ?? false),
      updatedAt: Value(updatedAt),
    ), mode: InsertMode.insertOrReplace);
  }
}
