import '../db/app_db.dart';
import '../sync/outbox.dart';

/// Shared plumbing for entity repos: every local write is also enqueued
/// to the outbox so the sync engine can push it; remote rows (from
/// realtime) are LWW-merged by each concrete repo's `applyRemote`.
abstract class SyncedRepo {
  SyncedRepo(this.db, this.outbox, this.userId);

  final AppDb db;
  final SyncOutbox outbox;
  final String userId;

  String get entity; // supabase table name
  DateTime get nowUtc => DateTime.now().toUtc();
}
