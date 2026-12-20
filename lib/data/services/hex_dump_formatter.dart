import 'dart:typed_data';

class HexDumpRow {
  const HexDumpRow({
    required this.offset,
    required this.hexPart,
    required this.asciiPart,
    required this.formattedLine,
  });

  final int offset;
  final String hexPart;
  final String asciiPart;
  final String formattedLine;
}

class HexDumpFormatter {
  HexDumpFormatter._();

  static List<HexDumpRow> format(Uint8List bytes, {int bytesPerLine = 16}) {
    if (bytes.isEmpty || bytesPerLine <= 0) {
      return const [];
    }

    final rows = <HexDumpRow>[];
    final midPoint = bytesPerLine >= 8 ? bytesPerLine ~/ 2 : -1;

    for (var offset = 0; offset < bytes.length; offset += bytesPerLine) {
      final offsetStr = offset.toRadixString(16).toUpperCase().padLeft(4, '0');
      final hexBuffer = StringBuffer();
      final asciiBuffer = StringBuffer();

      for (var i = 0; i < bytesPerLine; i++) {
        if (i > 0) {
          hexBuffer.write(' ');
          if (i == midPoint) {
            hexBuffer.write(' ');
          }
        }

        final index = offset + i;
        if (index < bytes.length) {
          final byte = bytes[index];
          hexBuffer.write(byte.toRadixString(16).toUpperCase().padLeft(2, '0'));
          if (byte >= 0x20 && byte <= 0x7E) {
            asciiBuffer.writeCharCode(byte);
          } else {
            asciiBuffer.write('.');
          }
        } else {
          hexBuffer.write('  ');
        }
      }

      final hexPart = hexBuffer.toString();
      final asciiPart = asciiBuffer.toString();
      final formattedLine = '$offsetStr  $hexPart  $asciiPart';

      rows.add(
        HexDumpRow(
          offset: offset,
          hexPart: hexPart,
          asciiPart: asciiPart,
          formattedLine: formattedLine,
        ),
      );
    }

    return rows;
  }
}
