import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ticktick/main.dart';

void main() {
  testWidgets('App renders placeholder screen', (WidgetTester tester) async {
    await tester.pumpWidget(const TickTickApp());
    expect(find.text('TickTick'), findsOneWidget);
    expect(find.text('Spine build — screens next'), findsOneWidget);
  });

  testWidgets('Counter increments smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const TickTickApp());
    expect(find.text('0'), findsOneWidget);
    expect(find.text('1'), findsNothing);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.text('0'), findsNothing);
    expect(find.text('1'), findsOneWidget);
  });
}