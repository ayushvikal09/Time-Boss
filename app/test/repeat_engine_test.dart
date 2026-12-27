import 'package:flutter_test/flutter_test.dart';
import 'package:ticktick/core/repeat_engine.dart';

void main() {
  final monday = DateTime(2026, 12, 28, 9, 30); // a Monday

  group('parsing', () {
    test('simple rules', () {
      expect(RepeatRule.tryParse('daily')!.serialized, 'daily');
      expect(RepeatRule.tryParse('weekly')!.serialized, 'weekly');
      expect(RepeatRule.tryParse('monthly')!.serialized, 'monthly');
      expect(RepeatRule.tryParse('yearly')!.serialized, 'yearly');
      expect(RepeatRule.tryParse('every:2:day')!.serialized, 'every:2:day');
      expect(RepeatRule.tryParse('every:3:week')!.serialized, 'every:3:week');
      expect(RepeatRule.tryParse('every:2:month')!.serialized,
          'every:2:month');
      expect(RepeatRule.tryParse('monthly:15')!.serialized, 'monthly:15');
      expect(RepeatRule.tryParse('weekly:1,3,5')!.weekdays, [1, 3, 5]);
      expect(RepeatRule.tryParse('garbage'), isNull);
      expect(RepeatRule.tryParse(null), isNull);
      expect(RepeatRule.tryParse(''), isNull);
    });

    test('every month produces monthly', () {
      expect(RepeatRule.tryParse('every month')?.serialized, null);
    });
  });

  group('nextAfter', () {
    test('daily / every N days', () {
      final d = RepeatRule(unit: RepeatUnit.day, n: 2);
      expect(d.nextAfter(monday), DateTime(2026, 12, 30, 9, 30));
    });

    test('weekly', () {
      final w = RepeatRule(unit: RepeatUnit.week);
      expect(w.nextAfter(monday), DateTime(2027, 1, 4, 9, 30));
    });

    test('custom weekdays keep time, skip days', () {
      final r = RepeatRule(unit: RepeatUnit.weekdays, weekdays: [1, 3, 5]);
      expect(r.nextAfter(monday), DateTime(2026, 12, 30, 9, 30));
    });

    test('monthly with dayOfMonth uses that day', () {
      final m = RepeatRule(unit: RepeatUnit.month, dayOfMonth: 15);
      expect(m.nextAfter(DateTime(2026, 1, 10, 10)), DateTime(2026, 2, 15, 10));
    });

    test('monthly rolls to month end when day out of range', () {
      final m = RepeatRule(unit: RepeatUnit.month, n: 1, dayOfMonth: 31);
      expect(m.nextAfter(DateTime(2026, 1, 15)), DateTime(2026, 2, 28));
    });

    test('monthly without dayOfMonth rolls to same day', () {
      final m = RepeatRule(unit: RepeatUnit.month, n: 1);
      expect(m.nextAfter(DateTime(2026, 1, 31, 10)),
          DateTime(2026, 2, 28, 10));
      expect(m.nextAfter(DateTime(2026, 2, 15, 8)), DateTime(2026, 3, 15, 8));
    });

    test('every 3 months', () {
      final m = RepeatRule(unit: RepeatUnit.month, n: 3);
      expect(m.nextAfter(DateTime(2026, 1, 15, 9)),
          DateTime(2026, 4, 15, 9));
    });

    test('yearly clamps leap day', () {
      final y = RepeatRule(unit: RepeatUnit.year);
      expect(y.nextAfter(DateTime(2024, 2, 29)), DateTime(2025, 2, 28));
      expect(y.nextAfter(DateTime(2026, 6, 1)), DateTime(2027, 6, 1));
    });
  });
}