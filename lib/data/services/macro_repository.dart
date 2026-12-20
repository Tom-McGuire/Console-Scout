import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/console_macro.dart';
import '../../domain/models/pacing_config.dart';

class MacroRepository {
  static const String _fileName = 'console_macros.json';
  static const int _maxImportLength = 1024 * 1024; // 1 MiB safety limit

  static List<ConsoleMacro> defaultMacros() {
    return const [
      // Cisco Switch
      ConsoleMacro(
        id: 'cisco-show-version',
        group: 'Cisco Switch',
        name: 'show version',
        command: 'show version',
      ),
      ConsoleMacro(
        id: 'cisco-show-running-config',
        group: 'Cisco Switch',
        name: 'show running-config',
        command: 'show running-config',
      ),
      ConsoleMacro(
        id: 'cisco-show-interfaces-status',
        group: 'Cisco Switch',
        name: 'show interfaces status',
        command: 'show interfaces status',
      ),
      ConsoleMacro(
        id: 'cisco-show-ip-interface-brief',
        group: 'Cisco Switch',
        name: 'show ip interface brief',
        command: 'show ip interface brief',
      ),
      ConsoleMacro(
        id: 'cisco-write-memory',
        group: 'Cisco Switch',
        name: 'write memory',
        command: 'write memory',
      ),
      // Netgear M4250
      ConsoleMacro(
        id: 'netgear-show-switch',
        group: 'Netgear M4250',
        name: 'show switch',
        command: 'show switch',
      ),
      ConsoleMacro(
        id: 'netgear-show-vlan',
        group: 'Netgear M4250',
        name: 'show vlan',
        command: 'show vlan',
      ),
      ConsoleMacro(
        id: 'netgear-show-port-all',
        group: 'Netgear M4250',
        name: 'show port all',
        command: 'show port all',
      ),
      // Projector RS-232
      ConsoleMacro(
        id: 'proj-power-on',
        group: 'Projector RS-232',
        name: 'Power ON',
        command: r'\x02PON\x03',
        hexEscape: true,
        lineEnding: LineEnding.none,
      ),
      ConsoleMacro(
        id: 'proj-power-off',
        group: 'Projector RS-232',
        name: 'Power OFF',
        command: r'\x02POF\x03',
        hexEscape: true,
        lineEnding: LineEnding.none,
      ),
      ConsoleMacro(
        id: 'proj-input-hdmi1',
        group: 'Projector RS-232',
        name: 'Input HDMI 1',
        command: r'\x02IIS:HD1\x03',
        hexEscape: true,
        lineEnding: LineEnding.none,
      ),
      ConsoleMacro(
        id: 'proj-status-query',
        group: 'Projector RS-232',
        name: 'Status Query',
        command: r'\x02QPW\x03',
        hexEscape: true,
        lineEnding: LineEnding.none,
      ),
    ];
  }

  Future<File> _macrosFile() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, _fileName));
  }

  Future<List<ConsoleMacro>> loadMacros() async {
    try {
      final file = await _macrosFile();
      if (!await file.exists()) {
        return defaultMacros();
      }
      final raw = await file.readAsString();
      final parsed = importJson(raw);
      return parsed.isEmpty ? defaultMacros() : parsed;
    } catch (_) {
      return defaultMacros();
    }
  }

  Future<void> saveMacros(List<ConsoleMacro> macros) async {
    final file = await _macrosFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(exportJson(macros), flush: true);
  }

  static String exportJson(List<ConsoleMacro> macros) {
    final list = macros.map((m) => m.toJson()).toList();
    return const JsonEncoder.withIndent('  ').convert(list);
  }

  static List<ConsoleMacro> importJson(String rawJson) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty || trimmed.length > _maxImportLength) {
      return const [];
    }

    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! List) {
        return const [];
      }
      final result = <ConsoleMacro>[];
      for (final item in decoded) {
        final macro = ConsoleMacro.tryFromJson(item);
        if (macro != null) {
          result.add(macro);
        }
      }
      return result;
    } catch (_) {
      return const [];
    }
  }
}
