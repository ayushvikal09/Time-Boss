import 'package:drift/drift.dart';

import '../db/app_db.dart';
import '../models.dart';
import '../sync/outbox.dart';
import 'synced_repo.dart';

class PomodoroRepo extends SyncedRepo {
  PomodoroRepo(super.db, super.outbox, super.userId);

  @override
  String get entity => 'pomodoro_sessions';

  Future<PomodoroSessionModel> log({
    String? taskId,
    required DateTime startedAt,
    int duration = 1500,
    bool completed = false,
    String id,
  }) async {
    await db.into(db.pomodoroSessions).insert(PomodoroSessionsCompanion(
      id: Value(id),
      userId: Value(userId),
      taskId: Value(taskId),
      startedAt: Value(startedAt.toUtc()),
      duration: Value(duration),
      completed: Value(completed),
      createdAt: Value(nowUtc),
    ));
    await outbox.enqueue(
      entity: entity,
      entityId: id,
      operation: 'upsert',
      payload: PomodoroSessionModel(
        id: id,
        userId: userId,
        taskId: taskId,
        startedAt: startedAt,
        duration: duration,
        completed: completed,
      ).toSupabaseJson(),
    );
    return PomodoroSessionModel(
      id: id,
      userId: userId,
      taskId: taskId,
      startedAt: startedAt,
      duration: duration,
      completed: completed,
    );
  }

  Future<List<PomodoroSessionModel>> forTask(String taskId) async {
    final q = db.select(db.pomodoroSessions)
      ..where((t) => t.taskId.equals(taskId) & t.userId.equals(userId));
    return (await q.get()).map(PomodoroSessionModel.fromDb).toList();
  }

  Future<List<PomodoroSessionModel>> recent(int limit) async {
    final q = db.select(db.pomodoroSessions)
      ..where((t) => t.userId.equals(userId))
      ..orderBy([(t) => OrderingTerm(expression: t.startedAt, mode: OrderingMode.desc)])
      ..limit(limit);
    return (await q.get()).map(PomodoroSessionModel.fromDb).toList();
  }

  /// Total focus seconds completed on [day] (all tasks or one).
  Future<int> focusSecondsOn(DateTime day, {String? taskId}) async {
    final start = DateTime(day.year, day.month, day.day).toUtc();
    final end = start.add(const Duration(days: 1));
    final q = db.select(db.pomodoroSessions)
      ..where((t) =>
          t.userId.equals(userId) &
          t.completed.isTrue() &
          t.startedAt.isBetween(start, end) &
          (taskId == null ? t.userId.equals(userId) : t.taskId.equals(taskId)));
    final rows = await q.get();
    return rows.map((r) => r.duration).fold<int>(0, (a, b) => a + b);
  }

  Future<void> applyRemote(Map<String, dynamic> row) async {
    // Append-only log: no LWW needed, just insert-if-missing.
    await db.into(db.pomodoroSessions).insert(PomodoroSessionsCompanion(
      id: Value(row['id'] as String),
      userId: Value(row['user_id'] as String),
      taskId: Value(row['task_id'] as String?),
      startedAt: Value(DateTime.parse(row['started_at'] as String).toUtc()),
      duration: Value((row['duration'] as num?)?.toInt() ?? 1500),
      completed: Value((row['completed'] as bool?) ?? false),
      createdAt: Value(
          (row['created_at'] == null)
              ? nowUtc
              : DateTime.parse(row['created_at'] as String).toUtc()),
    ), mode: InsertMode.insertOrReplace);
  }
}
