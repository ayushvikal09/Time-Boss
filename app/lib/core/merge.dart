/// Field-level last-write-wins merge between a local row and a row
/// received from realtime. [localUpdatedAt] == null means the row is new
/// locally, so the remote value wins for every field.
///
/// [local] and [remote] are JSON maps of the same shape (snake_case
/// supabase rows or local JSON). jsonb-list fields (subtasks, tags,
/// milestones) merge by id union; everything else is scalar LWW.
library;

const jsonbListFields = ['subtasks', 'tags', 'milestones', 'remind'];

Map<String, dynamic> lwwMerge(
  Map<String, dynamic> local, {
  required Map<String, dynamic> remote,
  required DateTime localUpdatedAt,
  required DateTime remoteUpdatedAt,
}) {
  final out = Map<String, dynamic>.from(local);
  final remoteWins =
      localUpdatedAt.isBefore(remoteUpdatedAt) || remoteUpdatedAt.isAfter(localUpdatedAt);

  for (final key in remote.keys) {
    if (local[key] == null) {
      out[key] = remote[key];
      continue;
    }
    if (remoteWins) {
      out[key] = remote[key];
      continue;
    }
    // Local wins or ties: keep local, except union jsonb lists so work
    // done on both sides is never lost.
    if (jsonbListFields.contains(key) && remote[key] is List) {
      out[key] = _unionLists(local[key] as List, remote[key] as List);
    }
  }
  // updated_at is itself part of the rule.
  out['updated_at'] =
      remoteWins ? remote['updated_at'] : local['updated_at'];
  return out;
}

/// Union of two lists of item maps, matched by 'id' when present,
/// otherwise by value equality.
List<dynamic> _unionLists(List<dynamic> a, List<dynamic> b) {
  final out = <dynamic>[...a];
  final seenIds = <String?>{};
  for (final item in a) {
    seenIds.add(item is Map ? (item['id']?.toString()) : null);
  }
  for (final item in b) {
    final id = item is Map ? item['id']?.toString() : null;
    if (id != null) {
      if (!seenIds.contains(id)) {
        out.add(item);
        seenIds.add(id);
      }
    } else {
      if (!a.contains(item)) {
        out.add(item);
        seenIds.add(null);
      }
    }
  }
  return out;
}
