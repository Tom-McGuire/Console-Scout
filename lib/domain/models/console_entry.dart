import 'dart:typed_data';

enum ConsoleDirection {
  rx('RX'),
  tx('TX'),
  system('SYS');

  const ConsoleDirection(this.tag);

  final String tag;
}

class ConsoleEntry {
  const ConsoleEntry({
    required this.id,
    required this.timestamp,
    required this.direction,
    required this.rawBytes,
    required this.text,
  });

  final int id;
  final DateTime timestamp;
  final ConsoleDirection direction;
  final Uint8List rawBytes;
  final String text;
}
