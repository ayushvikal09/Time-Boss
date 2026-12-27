import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../db/app_db.dart';
import '../sync/outbox.dart';
import 'realtime_listener.dart';

/// Concrete row dispatchers (LWW merges) from the repos. Kept in
/// [SyncService] to avoid circular imports; install via [setRowHandlers].
abstract class RealtimeRowHandler {
  void onList(Map<String, dynamic> row);
  void onTask(Map<String, dynamic> row);
  void onGoal(Map<String, dynamic> row);
  void onPomodoro(Map<String, dynamic> row);
}

/// Debounced, user-scoped sync engine.
///
/// Responsibilities:
/// * Debounce outbound writes (1s of local activity) and drain the
///   [Outbox] to Supabase.
/// * Subscribe to realtime changes via [RealtimeListener] and forward rows
///   to the appropriate [RealtimeRowHandler] so repos can LWW-merge.
/// * Track per-table watermarks in [SyncWatermarks] so full refreshes
///   respect the last-seen boundary for that user/table.
class SyncService {
  SyncService({
    required SupabaseClient supabase,
    required AppDb db,
    required SyncOutbox outbox,
    required RealtimeListener listener,
  })  : _supabase = supabase,
        _db = db,
        _outbox = outbox,
        _listener = listener;

  final SupabaseClient _supabase;
  final AppDb _db;
  final SyncOutbox _outbox;
  final RealtimeListener _listener;

  static const _debounceDuration = Duration(seconds: 1);
  static const _tables = ['lists', 'tasks', 'goals', 'pomodoro_sessions'];

  Timer? _debounce;
  Future<void>? _drainInFlight;
  String? _userId;
  RealtimeRowHandler? _rowHandler;

  /// Called by the UI for "Sync now" and connectivity restoration.
  Future<void> flushNow() => _flushOutbox();

  /// Call after any local write to debounce a push 1 second later.
  void onLocalWrite() {
    _debounce?.cancel();
    _debounce = Timer(_debounceDuration, _flushOutbox);
  }

  /// Install the row dispatcher (repos' `applyRemote` wrappers).
  void setRowHandlers(RealtimeRowHandler handler) => _rowHandler = handler;

  /// Subscribe to auth state and start/stop sync on sign-in/out.
  Future<void> initialize() async {
    await _supabase.auth.onAuthStateChange().listen((event) {
      final userId = event.session?.user.id;
      if (userId == _userId) return;
      _userId = userId;
      if (userId == null) {
        unawaited(_listener.stop());
      } else {
        unawaited(_onUserSignedIn(userId));
      }
    });

    final initial = _supabase.auth.currentUser?.id;
    if (initial != null) {
      _userId = initial;
      unawaited(_onUserSignedIn(initial));
    }
  }

  Future<void> _onUserSignedIn(String userId) async {
    _listener.onRow = _onRow;
    await _listener.start(userId);
    await _flushOutbox();
  }

  /// Route a realtime row to the right repo handler. Deletes ignored.
  void _onRow(String table, Map<String, dynamic> row, String eventType) {
    if (eventType == 'DELETE') return;
    final handler = _rowHandler;
    if (handler == null) return;
    switch (table) {
      case 'lists':
        handler.onList(row);
        break;
      case 'tasks':
        handler.onTask(row);
        break;
      case 'goals':
        handler.onGoal(row);
        break;
      case 'pomodoro_sessions':
        handler.onPomodoro(row);
        break;
    }
  }

  /// Drain the outbox, stopping on auth loss. Transient failures leave
  /// rows queued; the debounce timer retries.
  Future<void> _flushOutbox() async {
    if (_drainInFlight != null) return _drainInFlight!;
    if (_supabase.auth.currentUser == null) return;

    final future = _drainAndTrack();
    _drainInFlight = future;
    try {
      await future;
    } finally {
      _drainInFlight = null;
    }
  }

  Future<void> _drainAndTrack() async {
    try {
      await drainOutbox(
        outbox: _outbox,
        shouldStop: () => _supabase.auth.currentUser == null,
      );
    } on SyncSendError catch (e) {
      debugPrint('[sync] drain paused: ${e.message}');
    } catch (e) {
      debugPrint('[sync] drain failed: $e');
    }
  }

  /// Drop rows that failed to send more than [maxRetries] times.
  Future<int> pruneRetries({int maxRetries = 5}) =>
      dropStale(_outbox, maxRetries: maxRetries);

  /// Record that [table] has been observed up to [timestamp] for [userId].
  Future<void> markWatermark(
      String userId, String table, DateTime timestamp) async {
    await _db.into(_db.syncWatermarks).insert(
          SyncWatermarksCompanion(
            userId: Value(userId),
            tableRef: Value(table),
            lastSeen: Value(timestamp),
          ),
        ).go();
  }

  /// Fetch the stored watermark for a table, if any.
  Future<DateTime?> getWatermark(String userId, String table) async {
    final q = _db.select(_db.syncWatermarks)
      ..where((t) => t.userId.equals(userId) & t.tableRef.equals(table));
    final row = await q.getSingleOrNull();
    return row?.lastSeen;
  }
}
