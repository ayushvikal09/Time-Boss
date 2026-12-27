import 'package:flutter_test/flutter_test.dart';
import 'package:ticktick/core/merge.dart';

void main() {
  group('lwwMerge', () {
    final t = DateTime.utc(2026, 12, 20, 12);

    test('remote newer wins per-field', () {
      final local = <String, dynamic>{
        'title': 'old',
        'notes': 'keep-note',
        'completed': false,
        'updated_at': t,
      };
      final remote = <String, dynamic>{
        'title': 'new',
        'completed': true,
        'updated_at': t.add(const Duration(hours: 1)),
      };
      final merged = lwwMerge(local,
          remote: remote,
          localUpdatedAt: t,
          remoteUpdatedAt: t.add(const Duration(hours: 1)));
      expect(merged['title'], 'new');
      expect(merged['notes'], 'keep-note'); // local-only field preserved
      expect(merged['completed'], true);
      expect(merged['updated_at'], remote['updated_at']);
    });

    test('local newer keeps local, unions jsonb lists', () {
      final local = <String, dynamic>{
        'tags': ['a'],
        'subtasks': [
          {'id': '1', 'title': 's1'},
        ],
        'updated_at': t.add(const Duration(days: 1)),
      };
      final remote = <String, dynamic>{
        'tags': ['b'],
        'subtasks': [
          {'id': '2', 'title': 's2'},
        ],
        'updated_at': t,
      };
      final merged = lwwMerge(local,
          remote: remote,
          localUpdatedAt: t.add(const Duration(days: 1)),
          remoteUpdatedAt: t);
      final tags = merged['tags'] as List;
      expect(tags, containsAll(['a', 'b']));
      final subs = merged['subtasks'] as List;
      expect((subs[0] as Map)['id'], '1');
      expect((subs[1] as Map)['id'], '2');
      expect(merged['updated_at'], local['updated_at']);
    });

    test('tie goes to remote', () {
      final local = <String, dynamic>{'title': 'x', 'updated_at': t};
      final remote = <String, dynamic>{'title': 'y', 'updated_at': t};
      final merged = lwwMerge(local,
          remote: remote, localUpdatedAt: t, remoteUpdatedAt: t);
      expect(merged['title'], 'y');
    });

    test('null local field takes remote value', () {
      final local = <String, dynamic>{'notes': null, 'updated_at': t};
      final remote = <String, dynamic>{
        'notes': 'hi',
        'updated_at': t,
      };
      final merged = lwwMerge(local,
          remote: remote, localUpdatedAt: t, remoteUpdatedAt: t);
      expect(merged['notes'], 'hi');
    });
  });
}
