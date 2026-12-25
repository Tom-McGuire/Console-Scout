import 'dart:math';
import 'dart:typed_data';

import 'package:console_scout/data/services/ansi_parser.dart';
import 'package:console_scout/data/services/hex_dump_formatter.dart';
import 'package:console_scout/data/services/hex_escape_parser.dart';
import 'package:console_scout/data/services/macro_repository.dart';
import 'package:console_scout/data/services/osc_codec.dart';
import 'package:console_scout/data/services/transports/telnet_transport.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Security & Fuzz Tests', () {
    test('HexEscapeParser.parse handles malformed, oversized, and random inputs', () {
      final rng = Random(42);
      final edgeCases = <String>[
        '',
        r'\x',
        r'\X',
        r'\x0',
        r'\xZZ',
        r'\xG1',
        r'\',
        '\\',
        '\x00',
        '\x00\x01\x02\xFF',
        r'AA BB ZZ',
        r'02 50 4F 4E 03',
        r'\x02PON\x03\x',
        'A' * 50000,
        r'\x41' * 12500,
        String.fromCharCodes(List<int>.generate(2048, (i) => i % 256)),
      ];

      for (final input in edgeCases) {
        expect(() => HexEscapeParser.parse(input, hexEscapeEnabled: true), returnsNormally);
        expect(() => HexEscapeParser.parse(input, hexEscapeEnabled: false), returnsNormally);
      }

      // Fuzz 200 random binary-like strings (avoiding lone UTF-16 surrogates in String.fromCharCodes)
      for (var i = 0; i < 200; i++) {
        final len = rng.nextInt(512);
        final codes = List<int>.generate(len, (_) {
          final v = rng.nextInt(256);
          return v;
        });
        final s = String.fromCharCodes(codes);
        expect(() => HexEscapeParser.parse(s, hexEscapeEnabled: true), returnsNormally);
        expect(() => HexEscapeParser.parse(s, hexEscapeEnabled: false), returnsNormally);
      }
    });

    test('AnsiParser.parse and stripAnsi handle truncated CSI, malformed params, OSC, and random inputs', () {
      final rng = Random(1337);
      final edgeCases = <String>[
        '',
        '\x1B',
        '\x1B[',
        '\x1B[31',
        '\x1B[31;',
        '\x1B[999999;abc;mhello',
        '\x1B[;;;m',
        '\x1B[-1;0;99999999999999999999m',
        '\x1B]0;Window Title\x07after',
        '\x1B]0;Window Title\x1B\\after',
        '\x1B]0;unterminated osc',
        '\x1B]unterminated\x1B',
        '\x00\x1B[\x00m\x00',
        '\x1B[2J\x1B[H\x1B[32mOK\x1B[0m',
        'A' * 32768,
      ];

      for (final input in edgeCases) {
        expect(() => AnsiParser.parse(input), returnsNormally);
        expect(() => AnsiParser.stripAnsi(input), returnsNormally);
      }

      for (var i = 0; i < 200; i++) {
        final len = rng.nextInt(512);
        final codes = List<int>.generate(len, (_) {
          final pick = rng.nextInt(10);
          if (pick == 0) return 0x1B;
          if (pick == 1) return 0x5B;
          if (pick == 2) return 0x5D;
          if (pick == 3) return 0x07;
          if (pick == 4) return 0x00;
          return rng.nextInt(128);
        });
        final s = String.fromCharCodes(codes);
        expect(() => AnsiParser.parse(s), returnsNormally);
        expect(() => AnsiParser.stripAnsi(s), returnsNormally);
      }
    });

    test('TelnetIacParser.process handles truncated IAC, unterminated SB, IAC IAC, and 64KB fuzz frames', () {
      final parser = TelnetIacParser();

      final edgeChunks = <List<int>>[
        const [],
        const [0xFF], // truncated IAC
        const [0xFF, 0xFB], // IAC WILL without option
        const [0x01], // option arriving in next chunk
        const [0xFF, 0xFF], // IAC IAC -> literal 0xFF
        const [0xFF, 0xFA, 0x18, 0x00], // unterminated IAC SB
        const [0x41, 0x42, 0xFF], // IAC inside SB at chunk boundary
        const [0xF0], // SE completing SB
        const [0xFF, 0xFA, 0x01, 0xFF, 0xFF, 0x02, 0xFF, 0xF0], // escaped 0xFF inside SB
      ];

      for (final chunk in edgeChunks) {
        expect(() => parser.process(Uint8List.fromList(chunk)), returnsNormally);
      }

      parser.reset();
      final rng = Random(9001);
      final bigFrame = Uint8List.fromList(
        List<int>.generate(65536, (_) => rng.nextInt(256)),
      );
      expect(() => parser.process(bigFrame), returnsNormally);
    });

    test('HexDumpFormatter.format handles empty, boundary lengths, and random slices', () {
      final rng = Random(77);
      final lengths = [0, 1, 15, 16, 17, 31, 32, 33, 256];

      for (final len in lengths) {
        final data = Uint8List.fromList(
          List<int>.generate(len, (i) => i % 256),
        );
        final rows = HexDumpFormatter.format(data);
        if (len == 0) {
          expect(rows, isEmpty);
        } else {
          expect(rows.length, (len + 15) ~/ 16);
        }
      }

      for (var i = 0; i < 100; i++) {
        final len = rng.nextInt(512);
        final data = Uint8List.fromList(
          List<int>.generate(len, (_) => rng.nextInt(256)),
        );
        expect(() => HexDumpFormatter.format(data), returnsNormally);
      }
    });

    test('MacroRepository.importJson handles invalid JSON, wrong root types, and malformed entries', () {
      final malformedInputs = <String>[
        '',
        '   ',
        'not json at all',
        '{"id": "1", "name": "test"}',
        '123',
        'true',
        'null',
        '[{"id": 123, "name": null, "command": []}]',
        '[{}]',
        '[{"group": 42, "name": "ok", "command": "show ver", "hexEscape": "yes"}]',
        '[{"id": "a", "name": "b", "command": "c"}, "invalid-item", 99]',
      ];

      for (final raw in malformedInputs) {
        expect(() => MacroRepository.importJson(raw), returnsNormally);
      }

      expect(MacroRepository.importJson(''), isEmpty);
      expect(MacroRepository.importJson('{}'), isEmpty);
      expect(MacroRepository.importJson('123'), isEmpty);
      expect(MacroRepository.importJson('not json'), isEmpty);
    });

    test('OscCodec handles empty, truncated, oversized blobs, nested bundles, and random bytes', () {
      final malformedPackets = <Uint8List>[
        Uint8List(0),
        Uint8List.fromList([0x2F]),
        Uint8List.fromList('/a'.codeUnits), // no NUL terminator
        Uint8List.fromList('/a\x00\x00,i\x00\x00'.codeUnits), // truncated int32
        Uint8List.fromList([
          ...'/b\x00\x00,b\x00\x00'.codeUnits,
          0x7F, 0xFF, 0xFF, 0xFF, // oversized blob length
        ]),
        Uint8List.fromList('#bundle\x00'.codeUnits), // truncated bundle header
        Uint8List.fromList([
          ...'#bundle\x00'.codeUnits,
          0, 0, 0, 0, 0, 0, 0, 1,
          0x7F, 0xFF, 0xFF, 0xFF, // oversized element size
        ]),
        Uint8List.fromList([
          ...'#bundle\x00'.codeUnits,
          0, 0, 0, 0, 0, 0, 0, 1,
          0xFF, 0xFF, 0xFF, 0xFF, // negative element size
        ]),
      ];

      for (final pkt in malformedPackets) {
        expect(() => OscCodec.decode(pkt), returnsNormally);
        expect(() => OscCodec.tryFormat(pkt), returnsNormally);
      }

      // Deeply nested bundle
      var nested = OscCodec.encodeLine('/deep');
      for (var i = 0; i < 10; i++) {
        final len = ByteData(4)..setInt32(0, nested.length, Endian.big);
        final b = BytesBuilder(copy: false)
          ..add('#bundle\x00'.codeUnits)
          ..add(Uint8List(8))
          ..add(len.buffer.asUint8List())
          ..add(nested);
        nested = b.toBytes();
      }
      expect(() => OscCodec.decode(nested), returnsNormally);

      // Random binary fuzz packets
      final rng = Random(2026);
      for (var i = 0; i < 200; i++) {
        final len = rng.nextInt(96);
        final data = Uint8List.fromList(
          List<int>.generate(len, (_) => rng.nextInt(256)),
        );
        expect(() => OscCodec.decode(data), returnsNormally);
      }

      // Fuzz encoder inputs
      for (final s in ['', '   ', '"unterminated', r'\/\', 'i:notanint', 'f:NaN', '999999999999999999999']) {
        expect(() => OscCodec.encodeLine(s), returnsNormally);
      }
    });
  });
}
