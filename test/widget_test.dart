import 'package:console_scout/main.dart';
import 'package:console_scout/ui/widgets/guided_tour_overlay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('ConsoleScoutApp renders layout, runs Demo tour, and toggles Hex + ASCII', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const ConsoleScoutApp());
    await tester.pumpAndSettle();

    // Verify top control bar & empty state CTA
    expect(find.text('CONSOLE SCOUT'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('Demo'), findsOneWidget);
    expect(find.text('Buffered'), findsOneWidget);
    expect(find.text('Launch Demo Console'), findsOneWidget);

    // Tap Launch Demo Console CTA -> starts demo + GuidedTourOverlay
    await tester.tap(find.text('Launch Demo Console'));
    await tester.pumpAndSettle();

    expect(find.byType(GuidedTourOverlay), findsOneWidget);
    expect(find.text('Step 1 of 6'), findsOneWidget);
    expect(find.text('Exit Demo'), findsOneWidget);

    // Step through a couple steps, then exit demo
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 6'), findsOneWidget);

    await tester.tap(find.text('End Demo'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    // Verify demo data is auto-cleared and empty-state CTA returns
    expect(find.text('End Demo'), findsNothing);
    expect(find.text('Demo'), findsOneWidget);
    expect(find.text('Launch Demo Console'), findsOneWidget);

    // Toggle Hex + ASCII view and back without exceptions
    await tester.tap(find.text('Hex + ASCII'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
