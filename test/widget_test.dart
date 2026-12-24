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

  testWidgets('Network transport Host/IP and Port fields match 32px top bar height', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const ConsoleScoutApp());
    await tester.pumpAndSettle();

    // Switch transport from Serial to Telnet
    await tester.tap(find.text('Serial'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Telnet').last);
    await tester.pumpAndSettle();

    final telnetDropdownRect = tester.getRect(
      find.ancestor(
        of: find.text('Telnet'),
        matching: find.byType(Container),
      ).first,
    );
    final hostFieldRect = tester.getRect(
      find.ancestor(
        of: find.widgetWithText(TextField, '192.168.1.1'),
        matching: find.byType(SizedBox),
      ).first,
    );
    final portFieldRect = tester.getRect(
      find.ancestor(
        of: find.widgetWithText(TextField, '23'),
        matching: find.byType(SizedBox),
      ).first,
    );

    expect(hostFieldRect.height, 32.0);
    expect(portFieldRect.height, 32.0);
    expect(hostFieldRect.top, telnetDropdownRect.top);
    expect(hostFieldRect.bottom, telnetDropdownRect.bottom);
    expect(portFieldRect.top, telnetDropdownRect.top);
    expect(portFieldRect.bottom, telnetDropdownRect.bottom);

    final hostDecoratorRect = tester.getRect(
      find.descendant(
        of: find.widgetWithText(TextField, '192.168.1.1'),
        matching: find.byType(InputDecorator),
      ),
    );
    final portDecoratorRect = tester.getRect(
      find.descendant(
        of: find.widgetWithText(TextField, '23'),
        matching: find.byType(InputDecorator),
      ),
    );
    expect(hostDecoratorRect.height, 32.0);
    expect(portDecoratorRect.height, 32.0);
    expect(hostDecoratorRect.top, telnetDropdownRect.top);
    expect(hostDecoratorRect.bottom, telnetDropdownRect.bottom);
    expect(portDecoratorRect.top, telnetDropdownRect.top);
    expect(portDecoratorRect.bottom, telnetDropdownRect.bottom);
    expect(tester.takeException(), isNull);
  });

  testWidgets('UDP transport is selectable with default port 5000 and 32px inputs', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const ConsoleScoutApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Serial'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UDP').last);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, '192.168.1.1'), findsOneWidget);
    expect(find.widgetWithText(TextField, '5000'), findsOneWidget);

    final hostRect = tester.getRect(
      find.descendant(
        of: find.widgetWithText(TextField, '192.168.1.1'),
        matching: find.byType(InputDecorator),
      ),
    );
    final portRect = tester.getRect(
      find.descendant(
        of: find.widgetWithText(TextField, '5000'),
        matching: find.byType(InputDecorator),
      ),
    );
    expect(hostRect.height, 32.0);
    expect(portRect.height, 32.0);

    expect(find.text('Auto (OS Route)'), findsOneWidget);
    final nicDropdownRect = tester.getRect(
      find.ancestor(
        of: find.text('Auto (OS Route)'),
        matching: find.byType(Container),
      ).first,
    );
    expect(nicDropdownRect.height, 32.0);
    expect(tester.takeException(), isNull);
  });
}
