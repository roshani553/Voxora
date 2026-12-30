import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voxora/voxora/play_screen.dart';

void main() {
  testWidgets('selects and exits a voice game without starting the mic', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: PlayScreen())),
    );

    expect(find.text('Voice Bird 🐦'), findsOneWidget);
    expect(find.text('Magic Voice ✨'), findsOneWidget);
    expect(find.text('Play Now'), findsNWidgets(2));

    await tester.tap(find.text('Voice Bird 🐦'));
    await tester.pumpAndSettle();
    expect(find.text('Start Game'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to games'));
    await tester.pumpAndSettle();
    expect(find.text('Voice Bird 🐦'), findsOneWidget);
  });
}
