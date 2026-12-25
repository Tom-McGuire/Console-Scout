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
    final hostBoxRect = tester.getRect(
      find.ancestor(
        of: find.widgetWithText(TextField, '192.168.1.1'),
        matching: find.byType(Container),
      ).first,
    );
    final portBoxRect = tester.getRect(
      find.ancestor(
        of: find.widgetWithText(TextField, '23'),
        matching: find.byType(Container),
      ).first,
    );

    expect(hostBoxRect.height, 32.0);
    expect(portBoxRect.height, 32.0);
    expect(hostBoxRect.top, telnetDropdownRect.top);
    expect(hostBoxRect.bottom, telnetDropdownRect.bottom);
    expect(portBoxRect.top, telnetDropdownRect.top);
    expect(portBoxRect.bottom, telnetDropdownRect.bottom);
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

    final udpDropdownRect = tester.getRect(
      find.ancestor(
        of: find.text('UDP'),
        matching: find.byType(Container),
      ).first,
    );
    final hostRect = tester.getRect(
      find.ancestor(
        of: find.widgetWithText(TextField, '192.168.1.1'),
        matching: find.byType(Container),
      ).first,
    );
    final portRect = tester.getRect(
      find.ancestor(
        of: find.widgetWithText(TextField, '5000'),
        matching: find.byType(Container),
      ).first,
    );
    expect(hostRect.height, 32.0);
    expect(portRect.height, 32.0);
    expect(hostRect.top, udpDropdownRect.top);
    expect(hostRect.bottom, udpDropdownRect.bottom);
    expect(portRect.top, udpDropdownRect.top);
    expect(portRect.bottom, udpDropdownRect.bottom);

    expect(find.text('Auto (OS Route)'), findsOneWidget);
    final nicDropdownRect = tester.getRect(
      find.ancestor(
        of: find.text('Auto (OS Route)'),
        matching: find.byType(Container),
      ).first,
    );
    expect(nicDropdownRect.height, 32.0);
    expect(nicDropdownRect.top, udpDropdownRect.top);
    expect(nicDropdownRect.bottom, udpDropdownRect.bottom);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Macro groups start collapsed and new macro groups can be added', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const ConsoleScoutApp());
    await tester.pumpAndSettle();

    // Wait briefly if default macros load asynchronously from fallback
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    // If default macros are present, ensure their group starts collapsed
    if (find.text('Cisco Switch (5)').evaluate().isNotEmpty) {
      expect(find.text('Stage'), findsNothing);
      await tester.tap(find.text('Cisco Switch (5)'));
      await tester.pumpAndSettle();
      expect(find.text('Stage'), findsWidgets);
    }

    // Create a new empty macro group via the sidebar header button
    await tester.tap(find.byTooltip('New Macro Group'));
    await tester.pumpAndSettle();

    expect(find.text('New Macro Group'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Lighting Consoles');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    // New group starts collapsed as "Lighting Consoles (0)"
    expect(find.text('Lighting Consoles (0)'), findsOneWidget);
    expect(find.text('No macros in this group'), findsNothing);

    // Expanding shows the empty-state hint and delete group action
    await tester.tap(find.text('Lighting Consoles (0)'));
    await tester.pumpAndSettle();
    expect(find.text('No macros in this group'), findsOneWidget);
    expect(find.text('Delete Group'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OSC transport is selectable with default port 8000 and 32px controls', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const ConsoleScoutApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Serial'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OSC').last);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(TextField, '192.168.1.1'), findsOneWidget);
    expect(find.widgetWithText(TextField, '8000'), findsOneWidget);
    expect(find.text('Auto (OS Route)'), findsOneWidget);

    final oscDropdownRect = tester.getRect(
      find.ancestor(
        of: find.text('OSC'),
        matching: find.byType(Container),
      ).first,
    );
    final hostRect = tester.getRect(
      find.ancestor(
        of: find.widgetWithText(TextField, '192.168.1.1'),
        matching: find.byType(Container),
      ).first,
    );
    final portRect = tester.getRect(
      find.ancestor(
        of: find.widgetWithText(TextField, '8000'),
        matching: find.byType(Container),
      ).first,
    );
    final nicRect = tester.getRect(
      find.ancestor(
        of: find.text('Auto (OS Route)'),
        matching: find.byType(Container),
      ).first,
    );
    expect(hostRect.height, 32.0);
    expect(portRect.height, 32.0);
    expect(nicRect.height, 32.0);
    expect(hostRect.top, oscDropdownRect.top);
    expect(portRect.top, oscDropdownRect.top);
    expect(nicRect.top, oscDropdownRect.top);
    expect(tester.takeException(), isNull);
  });
}
