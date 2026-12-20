import 'dart:async';
import 'dart:convert';

import 'package:console_scout/data/services/paced_transmitter_service.dart';
import 'package:console_scout/domain/models/pacing_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PacedTransmitterService', () {
    test('sends characters in order with CR, LF, CRLF, and None line endings', () async {
      final sent = <int>[];
      final tx = PacedTransmitterService(
        onWriteBytes: (bytes) async {
          sent.addAll(bytes);
        },
      );
      addTearDown(tx.dispose);

      Future<List<int>> runWithEnding(LineEnding ending) async {
        sent.clear();
        await tx.sendCommand(
          'AB',
          PacingConfig(
            interCharDelayMs: 0,
            lineEnding: ending,
          ),
        );
        return List<int>.from(sent);
      }

      expect(await runWithEnding(LineEnding.cr), [0x41, 0x42, 0x0D]);
      expect(await runWithEnding(LineEnding.lf), [0x41, 0x42, 0x0A]);
      expect(await runWithEnding(LineEnding.crlf), [0x41, 0x42, 0x0D, 0x0A]);
      expect(await runWithEnding(LineEnding.none), [0x41, 0x42]);
    });

    test('supports hex escape mode for \\x02PON\\x03 and spaced hex bytes', () async {
      final sent = <int>[];
      final tx = PacedTransmitterService(
        onWriteBytes: (bytes) async {
          sent.addAll(bytes);
        },
      );
      addTearDown(tx.dispose);

      const config = PacingConfig(
        interCharDelayMs: 0,
        lineEnding: LineEnding.none,
        hexEscapeEnabled: true,
      );

      await tx.sendCommand(r'\x02PON\x03', config);
      expect(sent, [0x02, 0x50, 0x4F, 0x4E, 0x03]);

      sent.clear();
      await tx.sendCommand('02 50 4F 4E 03', config);
      expect(sent, [0x02, 0x50, 0x4F, 0x4E, 0x03]);
    });

    test('sends multi-line scripts in order and supports pause/resume/abort', () async {
      final sent = <int>[];
      final tx = PacedTransmitterService(
        onWriteBytes: (bytes) async {
          sent.addAll(bytes);
        },
      );
      addTearDown(tx.dispose);

      const fastConfig = PacingConfig(
        interCharDelayMs: 0,
        interLineDelayMs: 0,
        lineEnding: LineEnding.lf,
      );

      await tx.sendMultiLine('L1\nL2', fastConfig);
      expect(utf8.decode(sent), 'L1\nL2\n');

      // Pause & resume test
      sent.clear();
      final pausedFuture = tx.sendMultiLine(
        'ABC\nDEF',
        const PacingConfig(
          interCharDelayMs: 15,
          interLineDelayMs: 15,
          lineEnding: LineEnding.lf,
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));
      tx.pause();
      final countAtPause = sent.length;
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(sent.length, countAtPause);

      tx.resume();
      await pausedFuture;
      expect(utf8.decode(sent), 'ABC\nDEF\n');

      // Abort test
      sent.clear();
      final abortFuture = tx.sendMultiLine(
        '1234567890\n1234567890',
        const PacingConfig(
          interCharDelayMs: 25,
          interLineDelayMs: 25,
          lineEnding: LineEnding.lf,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 35));
      tx.abort();
      await abortFuture;
      expect(sent.length, lessThan(22));
    });

    test('waitForPrompt advances multi-line script when prompt matches', () async {
      final sentLines = <String>[];
      final currentLine = StringBuffer();
      late PacedTransmitterService tx;
      tx = PacedTransmitterService(
        onWriteBytes: (bytes) async {
          for (final b in bytes) {
            if (b == 0x0A) {
              sentLines.add(currentLine.toString());
              currentLine.clear();
              // Simulate device echoing prompt back shortly after receiving line
              unawaited(
                Future<void>.delayed(const Duration(milliseconds: 10), () {
                  tx.notifyRxText(
                    'CoreSwitch#',
                    const PacingConfig(waitForPrompt: true),
                  );
                }),
              );
            } else {
              currentLine.writeCharCode(b);
            }
          }
        },
      );
      addTearDown(tx.dispose);

      await tx.sendMultiLine(
        'conf t\nhostname SW1',
        const PacingConfig(
          interCharDelayMs: 0,
          interLineDelayMs: 0,
          lineEnding: LineEnding.lf,
          waitForPrompt: true,
          promptPattern: r'[#>$]\s*$',
        ),
      );

      expect(sentLines, ['conf t', 'hostname SW1']);
    });

    test('auto-pager sends 0x20 Space when --More-- is received', () async {
      final sent = <int>[];
      final tx = PacedTransmitterService(
        onWriteBytes: (bytes) async {
          sent.addAll(bytes);
        },
      );
      addTearDown(tx.dispose);

      tx.notifyRxText(
        'interface Gi1/0/1\r\n--More-- ',
        const PacingConfig(autoPagerEnabled: true),
      );

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(sent, [0x20]);
    });
  });
}
