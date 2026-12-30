import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voxora/voxora/studio_screen.dart';

void main() {
  testWidgets('Clear and empty-canvas export are handled', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: StudioScreen()),
      ),
    );

    final clear = find.text('Clear');
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pump();

    final export = find.text('Export PNG');
    await tester.ensureVisible(export);
    await tester.tap(export);
    await tester.pump();

    expect(
      find.text('Canvas is empty. Paint something before exporting.'),
      findsOneWidget,
    );
  });
}
