import 'package:flutter_test/flutter_test.dart';
import 'package:ticktick/core/nlp_parser.dart';

void main() {
  // Friday 2026-12-25, 08:00 local — weekday check anchor
  final now = DateTime(2026, 12, 25, 8, 0);

  ParsedTask parse(String s) => parseTaskInput(s, now: now);

  test('plain title', () {
    final p = parse('buy milk');
    expect(p.title, 'buy milk');
    expect(p.due, isNull);
  });

  test('list, tags, priority, notes', () {
    final p = parse('meet team @work #project #urgent !2 notes: bring deck');
    expect(p.listName, 'work');
    expect(p.tags, ['#project', '#urgent']);
    expect(p.priority, 2);
    expect(p.notes, 'bring deck');
    expect(p.title, 'meet team');
  });

  test('tomorrow 5pm', () {
    final p = parse('tomorrow 5pm meet');
    expect(p.due, DateTime(2026, 12, 26, 17));
  });

  test('time rolls to next day when passed', () {
    final p = parse('standup 7am');
    expect(p.due, DateTime(2026, 12, 26, 7));
  });

  test('time in the future stays today', () {
    final p = parse('focus 10am');
    expect(p.due, DateTime(2026, 12, 25, 10));
  });

  test('24h time', () {
    final p = parse('review 21:30');
    expect(p.due, DateTime(2026, 12, 25, 21, 30));
  });

  test('in N days / weeks / months', () {
    expect(parse('in 2 days pay').due, DateTime(2026, 12, 27));
    expect(parse('in 1 week ship').due, DateTime(2027, 1, 1));
    expect(parse('in 2 months review').due, DateTime(2027, 2, 25));
  });

  test('next friday', () {
    expect(parse('next friday demo').due, DateTime(2027, 1, 1));
  });

  test('bare weekday friday', () {
    expect(parse('friday gym').due, DateTime(2027, 1, 1));
  });

  test('day month form', () {
    expect(parse('25 jan deploy').due, DateTime(2027, 1, 25));
    expect(parse('jan 25 deploy').due, DateTime(2027, 1, 25));
  });

  test('ISO date', () {
    expect(parse('2026-01-01 new year').due, DateTime(2026, 1, 1));
  });

  test('repeats: daily/weekly/yearly', () {
    expect(parse('daily stretch').repeatRule, 'daily');
    expect(parse('weekly review').repeatRule, 'weekly');
    expect(parse('yearly tax').repeatRule, 'yearly');
    expect(parse('monthly report').repeatRule, 'monthly');
  });

  test('repeats: every N days/weeks', () {
    expect(parse('every 2 days water').repeatRule, 'every:2:day');
    expect(parse('every 3 weeks sprint').repeatRule, 'every:3:week');
  });

  test('repeats: every mon wed fri', () {
    final p = parse('every mon wed fri standup');
    expect(p.repeatRule, 'weekly:1,3,5');
    expect(p.title, 'standup');
  });

  test('repeats: every month', () {
    expect(parse('every month bill').repeatRule, 'monthly');
  });

  test('full blueprint example', () {
    final p = parse('tomorrow 5pm meet team @work #tag !2');
    expect(p.title, 'meet team');
    expect(p.listName, 'work');
    expect(p.tags, ['#tag']);
    expect(p.priority, 2);
    expect(p.due, DateTime(2026, 12, 26, 17));
  });

  test('start: phrase', () {
    final p = parse('focus block start: 9am notes: deep work');
    expect(p.start, DateTime(2026, 12, 25, 9));
    expect(p.notes, 'deep work');
    expect(p.title, 'focus block');
  });
}
