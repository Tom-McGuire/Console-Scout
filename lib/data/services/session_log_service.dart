import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/console_entry.dart';
import 'ansi_parser.dart';

class SessionLogService {
  static final DateFormat _timestampFormat = DateFormat('yyyy-MM-dd HH:mm:ss.SSS');
  static final DateFormat _fileNameFormat = DateFormat('yyyyMMdd_HHmmss');

  IOSink? _sink;
  String? _activeLogPath;

  bool get isAutoLogging => _sink != null;
  String? get activeLogPath => _activeLogPath;

  Future<String> startAutoLog({String? customDirectory}) async {
    await stopAutoLog();

    final Directory targetDir;
    if (customDirectory != null && customDirectory.trim().isNotEmpty) {
      targetDir = Directory(customDirectory.trim());
    } else {
      final docsDir = await getApplicationDocumentsDirectory();
      targetDir = Directory(p.join(docsDir.path, 'ConsoleScout', 'logs'));
    }

    await targetDir.create(recursive: true);

    final stamp = _fileNameFormat.format(DateTime.now());
    final logPath = p.join(targetDir.path, 'console_scout_$stamp.log');
    final file = File(logPath);

    _sink = file.openWrite(mode: FileMode.append);
    _activeLogPath = logPath;
    return logPath;
  }

  Future<void> appendEntry(ConsoleEntry entry) async {
    final sink = _sink;
    if (sink == null) return;

    final line = _formatEntryLine(
      entry,
      includeTimestamps: true,
      includeTags: true,
      stripAnsi: true,
    );
    sink.writeln(line);
    await sink.flush();
  }

  Future<void> stopAutoLog() async {
    final sink = _sink;
    _sink = null;
    _activeLogPath = null;
    if (sink != null) {
      await sink.flush();
      await sink.close();
    }
  }

  static String formatAsText(
    List<ConsoleEntry> entries, {
    bool includeTimestamps = true,
    bool includeTags = true,
    bool stripAnsi = true,
  }) {
    if (entries.isEmpty) return '';
    final lines = entries.map(
      (entry) => _formatEntryLine(
        entry,
        includeTimestamps: includeTimestamps,
        includeTags: includeTags,
        stripAnsi: stripAnsi,
      ),
    );
    return lines.join('\n');
  }

  static String formatAsCsv(List<ConsoleEntry> entries) {
    final buffer = StringBuffer()..writeln('id,timestamp,direction,text,hex');
    for (final entry in entries) {
      final ts = entry.timestamp.toIso8601String();
      final dir = entry.direction.tag;
      final cleanText = AnsiParser.stripAnsi(entry.text);
      final hex = entry.rawBytes
          .map((b) => b.toRadixString(16).toUpperCase().padLeft(2, '0'))
          .join(' ');
      buffer.writeln(
        '${entry.id},${_csvCell(ts)},${_csvCell(dir)},${_csvCell(cleanText)},${_csvCell(hex)}',
      );
    }
    return buffer.toString();
  }

  static String _formatEntryLine(
    ConsoleEntry entry, {
    required bool includeTimestamps,
    required bool includeTags,
    required bool stripAnsi,
  }) {
    final parts = <String>[];
    if (includeTimestamps) {
      parts.add('[${_timestampFormat.format(entry.timestamp)}]');
    }
    if (includeTags) {
      parts.add('[${entry.direction.tag}]');
    }
    final text = stripAnsi ? AnsiParser.stripAnsi(entry.text) : entry.text;
    parts.add(text);
    return parts.join(' ');
  }

  static String _csvCell(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }
}
