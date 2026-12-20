import 'dart:convert';
import 'dart:typed_data';

class HexEscapeParser {
  HexEscapeParser._();

  static final RegExp _hexByteRegex = RegExp(r'^[0-9a-fA-F]{2}$');
  static final RegExp _whitespaceOrComma = RegExp(r'[\s,]');
  static final RegExp _tokenSeparator = RegExp(r'[\s,]+');

  static Uint8List parse(String input, {required bool hexEscapeEnabled}) {
    if (!hexEscapeEnabled) {
      return Uint8List.fromList(utf8.encode(input));
    }

    final trimmed = input.trim();
    if (trimmed.isNotEmpty) {
      final tokens = trimmed
          .split(_tokenSeparator)
          .where((t) => t.isNotEmpty)
          .toList();
      if (tokens.isNotEmpty &&
          tokens.every(_hexByteRegex.hasMatch) &&
          (tokens.length >= 2 || _whitespaceOrComma.hasMatch(input))) {
        return Uint8List.fromList(
          tokens.map((t) => int.parse(t, radix: 16)).toList(),
        );
      }
    }

    final bytes = BytesBuilder(copy: false);
    var i = 0;
    while (i < input.length) {
      final codeUnit = input.codeUnitAt(i);
      if (codeUnit == 0x5C && i + 1 < input.length) {
        final next = input.codeUnitAt(i + 1);
        switch (next) {
          case 0x72: // 'r'
            bytes.addByte(0x0D);
            i += 2;
            continue;
          case 0x6E: // 'n'
            bytes.addByte(0x0A);
            i += 2;
            continue;
          case 0x74: // 't'
            bytes.addByte(0x09);
            i += 2;
            continue;
          case 0x5C: // '\'
            bytes.addByte(0x5C);
            i += 2;
            continue;
          case 0x78: // 'x'
          case 0x58: // 'X'
            if (i + 3 < input.length) {
              final hi = _hexDigit(input.codeUnitAt(i + 2));
              final lo = _hexDigit(input.codeUnitAt(i + 3));
              if (hi >= 0 && lo >= 0) {
                bytes.addByte((hi << 4) | lo);
                i += 4;
                continue;
              }
            }
            // Malformed or truncated \x sequence: emit literal '\' and advance.
            bytes.addByte(0x5C);
            i += 1;
            continue;
          default:
            bytes.addByte(0x5C);
            i += 1;
            continue;
        }
      }

      if (codeUnit >= 0xD800 &&
          codeUnit <= 0xDBFF &&
          i + 1 < input.length) {
        final low = input.codeUnitAt(i + 1);
        if (low >= 0xDC00 && low <= 0xDFFF) {
          bytes.add(utf8.encode(input.substring(i, i + 2)));
          i += 2;
          continue;
        }
      }

      bytes.add(utf8.encode(input.substring(i, i + 1)));
      i += 1;
    }

    return bytes.takeBytes();
  }

  static int _hexDigit(int codeUnit) {
    if (codeUnit >= 0x30 && codeUnit <= 0x39) return codeUnit - 0x30;
    if (codeUnit >= 0x41 && codeUnit <= 0x46) return codeUnit - 0x41 + 10;
    if (codeUnit >= 0x61 && codeUnit <= 0x66) return codeUnit - 0x61 + 10;
    return -1;
  }
}
