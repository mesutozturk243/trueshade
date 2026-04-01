import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trueshade/main.dart';

void main() {
  testWidgets('TrueShade app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const TrueShadeApp());
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
