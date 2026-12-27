import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_db.dart';

typedef SyncSender = Future<void> Function(
    String entity, String entityId, String operation, Map<String, dynamic> payload);

/// Queues local writes for cloud push. The sync engine debounces and
/// drains this; realtime rows from other devices bypass it.
class SyncOutbox {
  SyncOutbox(this._db, SyncSender sender) : _send = sender;

  final AppDb _db;
  final SyncSender _send;

  /// [payload] must already be in supabase snake_case JSON form.
  Future<int> enqueue({
    required String entity,
    required String entityId,
    required String operation,
    required Map<String, dynamic> payload,
  }) async {
    final row = OutboxCompanion(
      entity: Value(entity),
      entityId: Value(entityId),
      operation: Value(operation),
      payload: Value(jsonEncode(payload)),
      createdAt: Value(DateTime.now().toUtc()),
    );
    return _db.into(_db.outbox).insert(row);
  }

  Future<List<OutboxData>> peek(int limit) async {
    final q = _db.select(_db.outbox)
      ..orderBy([(t) => OrderingTerm(expression: t.rowId)])
      ..limit(limit);
    return q.get();
  }

  Future<int> pendingCount() =>
      _db.select(_db.outbox).get().then((rows) => rows.length);

  Future<void> remove(int rowId) async {
    await (_db.delete(_db.outbox)..where((t) => t.rowId.equals(rowId))).go();
  }

  /// Sends one row through [sender] and removes it on success.
  /// Throws [SyncSendError] on failure so the caller can bump attempts.
  Future<void> send(OutboxData row) async {
    final payload = jsonDecode(row.payload) as Map<String, dynamic>;
    await _send(row.entity, row.entityId, row.operation, payload);
  }

  Future<void> bumpAttempts(int rowId, int attempts) =>
      (_db.update(_db.outbox)
            ..where((t) => t.rowId.equals(rowId)))
          .write(OutboxCompanion(attempts: Value(attempts)));
}

/// Drains the outbox in FIFO order. Stops when [shouldStop] returns true
/// (e.g. network down) or the queue is empty; a failed send stops the
/// pass and leaves the row queued for retry.
Future<int> drainOutbox({
  required SyncOutbox outbox,
  int maxItems = 25,
  required bool Function() shouldStop,
}) async {
  var sent = 0;
  while (!shouldStop() && sent < maxItems) {
    final batch = await outbox.peek(maxItems - sent);
    if (batch.isEmpty) break;
    for (final row in batch) {
      try {
        await outbox.send(row);
        await outbox.remove(row.rowId);
        sent++;
      } on SyncSendError {
        await outbox.bumpAttempts(row.rowId, row.attempts + 1);
        return sent;
      }
    }
  }
  return sent;
}

/// Signals a non-recoverable send failure (auth, HTTP 4xx). Transient
/// failures (offline, 5xx, timeout) should throw [SyncSendError] too —
/// the outbox just retries; poison rows are dropped by [dropStale]
/// after `maxRetries` attempts.
class SyncSendError implements Exception {
  SyncSendError(this.message);
  final String message;
}

/// Drops outbox rows that failed too many times.
Future<int> dropStale(SyncOutbox outbox, {int maxRetries = 5}) async {
  final stale = await outbox.peek(1000);
  var dropped = 0;
  for (final row in stale) {
    if (row.attempts >= maxRetries) {
      await outbox.remove(row.rowId);
      dropped++;
    }
  }
  return dropped;
}