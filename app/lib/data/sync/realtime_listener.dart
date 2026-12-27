import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Thin wrapper around a Supabase Realtime channel.
///
/// Subscribes to `postgres_changes` for every synced table scoped to a
/// single user and forwards each row to a callback. The callback owns the
/// LWW merge (repos' `applyRemote`); this class only concerns itself with
/// connection lifecycle.
class RealtimeListener {
  RealtimeListener(this._supabase);

  final SupabaseClient _supabase;

  RealtimeChannel? _channel;
  String? _userId;

  /// Per-table row handler. Called as (table, row) for inserts/updates and
  /// (table, delete, 'delete') for deletes.
  void Function(String table, Map<String, dynamic> row, String eventType)? onRow;

  /// Returns true if the channel is still subscribed and alive.
  bool get isConnected => _channel?.status == RealtimeChannelStatus.subscribed;

  /// Subscribe to changes for [userId]. Idempotent for the same user.
  Future<void> start(String userId) async {
    if (_userId == userId && _channel != null) return;
    await stop();
    _userId = userId;

    final channel = _supabase.channel('sync-$userId');

    for (final table in const [
      'lists',
      'tasks',
      'goals',
      'pomodoro_sessions',
    ]) {
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              schema: 'public',
              value: userId,
            ),
            callback: (event) {
              final row = _rowFrom(event);
              if (row == null) return;
              onRow?.call(table, row, event.eventType);
            },
          );
    }

    _channel = channel;
    await channel.subscribe();
  }

  /// Extract the (possibly upserted) row from a realtime event.
  Map<String, dynamic>? _rowFrom(PostgresChangeEvent event) {
    final record = event.newRecord ?? event.oldRecord;
    if (record == null) return null;
    final map = record.toMap();
    return _decodeJsonb(map);
  }

  /// Supabase Realtime returns jsonb columns as JSON strings; local repos
  /// expect the decoded form for subtasks/tags/remind/milestones.
  Map<String, dynamic> _decodeJsonb(Map<String, dynamic> row) {
    final out = <String, dynamic>{...row};
    for (final key in const ['subtasks', 'tags', 'remind', 'milestones']) {
      final value = out[key];
      if (value is String && value.isNotEmpty) {
        try {
          final decoded = jsonDecode(value);
          if (decoded is List) out[key] = decoded;
        } catch (_) {
          // Leave the raw string; repos tolerate it.
        }
      }
    }
    return out;
  }

  /// Stop and remove the subscription.
  Future<void> stop() async {
    _userId = null;
    final channel = _channel;
    _channel = null;
    if (channel == null) return;
    try {
      await channel.unsubscribe();
    } catch (_) {
      // Ignore teardown errors during sign-out.
    }
  }
}
