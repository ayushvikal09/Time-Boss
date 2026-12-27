import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/merge.dart';
import '../db/app_db.dart';
import '../models.dart';
import '../sync/outbox.dart';
import 'synced_repo.dart';

class GoalRepo extends SyncedRepo {
  GoalRepo(super.db, super.outbox, super.userId);

  @override
  String get entity => 'goals';

  Future<List<GoalModel>> all() async {
    final q = db.select(db.goals)
      ..where((t) => t.userId.equals(userId));
    return (await q.get()).map(GoalModel.fromDb).toList();
  }

  Future<GoalModel> create(
      {required String title,
      String type = 'accumulation',
      double target = 1,
      String? unit,
      String? due,
      required String id,
      List<Map<String, dynamic>> milestones = const []}) async {
    final now = nowUtc;
    await db.into(db.goals).insert(GoalsCompanion(
      id: Value(id),
      userId: Value(userId),
      title: Value(title),
      type: Value(type),
      target: Value(target),
      unit: Value(unit),
      due: Value(due),
      milestones: Value(jsonEncode(milestones)),
      updatedAt: Value(now),
    ));
    await outbox.enqueue(
      entity: entity,
      entityId: id,
      operation: 'upsert',
      payload: GoalModel(
        id: id,
        userId: userId,
        title: title,
        type: type,
        target: target,
        unit: unit,
        due: due,
        milestones: milestones,
        updatedAt: now,
      ).toSupabaseJson(),
    );
    return GoalModel(
      id: id,
      userId: userId,
      title: title,
      type: type,
      target: target,
      unit: unit,
      due: due,
      milestones: milestones,
      updatedAt: now,
    );
  }

  Future<GoalModel> setProgress(String id, double progress,
      {List<Map<String, dynamic>>? milestones}) async {
    final now = nowUtc;
    await (db.update(db.goals)..where((t) => t.id.equals(id)))
        .write(GoalsCompanion(
      progress: Value(progress),
      updatedAt: Value(now),
      milestones: milestones == null
          ? const Value.absent()
          : Value(jsonEncode(milestones)),
    ));
    await outbox.enqueue(
      entity: entity,
      entityId: id,
      operation: 'upsert',
      payload: <String, dynamic>{
        'id': id,
        'progress': progress,
        if (milestones != null) 'milestones': milestones,
        'updated_at': now.toIso8601String(),
      },
    );
    final q = db.select(db.goals)..where((t) => t.id.equals(id));
    final rows = await q.get();
    final row = rows.isNotEmpty ? rows.first : null;
    if (row == null) throw StateError('goal $id not found');
    return GoalModel.fromDb(row);
  }

  Future<void> delete(String id) async {
    await (db.delete(db.goals)..where((t) => t.id.equals(id))).go();
    await outbox.enqueue(
        entity: entity, entityId: id, operation: 'delete', payload: const {});
  }

  Future<void> applyRemote(Map<String, dynamic> row) async {
    final now = DateTime.parse(row['updated_at'] as String).toUtc();
    final q = db.select(db.goals)
      ..where((t) => t.id.equals(row['id'] as String));
    final existingRows = await q.get();
    final existing = existingRows.isNotEmpty ? existingRows.first : null;
    if (existing == null) {
      await _writeRemote(row, now);
      return;
    }
    final local = <String, dynamic>{
      'id': existing.id,
      'user_id': existing.userId,
      'title': existing.title,
      'type': existing.type,
      'target': existing.target,
      'progress': existing.progress,
      'unit': existing.unit,
      'due': existing.due,
      'milestones': jsonDecode(existing.milestones),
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
    return db.into(db.goals).insert(GoalsCompanion(
      id: Value(row['id'] as String),
      userId: Value(row['user_id'] as String),
      title: Value(row['title'] as String),
      type: Value(row['type'] as String? ?? 'accumulation'),
      target: Value((row['target'] as num?)?.toDouble() ?? 1),
      progress: Value((row['progress'] as num?)?.toDouble() ?? 0),
      unit: Value(row['unit'] as String?),
      due: Value(row['due'] as String?),
      milestones: Value(jsonEncode(row['milestones'] ?? const [])),
      updatedAt: Value(updatedAt),
    ), mode: InsertMode.insertOrReplace);
  }
}
