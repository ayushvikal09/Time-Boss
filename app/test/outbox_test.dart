import 'package:drift/drift.dart';
import 'package:matcher/matcher.dart';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticktick/data/db/app_db.dart';
import 'package:ticktick/data/sync/outbox.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDb db;
  late SyncOutbox outbox;
  final sent = <String>[];

  Future<void> setUp() async {
    sent.clear();
    db = openInMemoryDb();
    outbox = SyncOutbox(db, (entity, id, op, payload) async {
      if (entity == 'poison' && op == 'upsert') {
        throw SyncSendError('permanent failure');
      }
      sent.add('$op:$id');
    });
  }

  test('enqueue + peek + remove round-trip', () async {
    await setUp();
    final id1 = await outbox.enqueue(
        entity: 'tasks', entityId: 'a', operation: 'upsert', payload: const {});
    final id2 = await outbox.enqueue(
        entity: 'tasks', entityId: 'b', operation: 'delete', payload: const {});
    expect(id1 < id2, isTrue); // FIFO

    final batch = await outbox.peek(10);
    expect(batch.length, 2);
    expect(batch.first.entity, 'tasks');

    await outbox.remove(id1);
    final remaining = await outbox.peek(10);
    expect(remaining.single.entityId, 'b');
  });

  test('drainOutbox sends in FIFO order and clears queue', () async {
    await setUp();
    for (final id in ['x', 'y', 'z']) {
      await outbox.enqueue(
          entity: 'lists', entityId: id, operation: 'upsert', payload: const {});
    }
    final n = await drainOutbox(outbox: outbox, shouldStop: () => false);
    expect(n, 3);
    expect(sent, ['upsert:x', 'upsert:y', 'upsert:z']);
    expect(await outbox.pendingCount(), 0);
  });

  test('drainOutbox stops at first failure, row stays queued', () async {
    await setUp();
    print('sent before: $sent');
    await outbox.enqueue(
        entity: 'lists', entityId: 'ok', operation: 'upsert', payload: const {});
    await outbox.enqueue(
        entity: 'poison', entityId: 'bad', operation: 'upsert', payload: const {});
    await outbox.enqueue(
        entity: 'lists', entityId: 'later', operation: 'upsert', payload: const {});

    print('peek: ${(await outbox.peek(10)).map((r) => '${r.entity}:${r.entityId}:${r.attempts}').toList()}');
    final n = await drainOutbox(outbox: outbox, shouldStop: () => false);
    print('sent after: $sent');
    expect(n, 1); // only 'ok' sent
    expect(sent, ['upsert:ok']);

    final remaining = await outbox.peek(10);
    expect(remaining.map((r) => r.entityId).toList(), ['bad', 'later']);
  });

  test('bumpAttempts + dropStale', () async {
    await setUp();
    final id = await outbox.enqueue(
        entity: 'poison', entityId: 'bad', operation: 'upsert', payload: const {});
    await outbox.bumpAttempts(id, 3);
    final dropped = await dropStale(outbox, maxRetries: 3);
    expect(dropped, 1);
    expect(await outbox.pendingCount(), 0);
  });

  test('shouldStop halts drain early', () async {
    await setUp();
    for (final id in ['a', 'b', 'c']) {
      await outbox.enqueue(
          entity: 'goals', entityId: id, operation: 'upsert', payload: const {});
    }
    final n = await drainOutbox(outbox: outbox, shouldStop: () => true);
    expect(n, 0);
    expect(await outbox.pendingCount(), 3);
  });
}