import 'dart:convert';
import 'dart:io';

import 'package:network_suite_shared/network_suite_shared_core.dart';
import 'package:path/path.dart' as p;

import '../../domain/models/console_macro.dart';
import '../../domain/models/pacing_config.dart';

class MacroRepository {
  static const String _fileName = 'console_macros.json';
  static const String _groupsFileName = 'macro_groups.json';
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
      // OSC Show Control
      ConsoleMacro(
        id: 'osc-qlab-go',
        group: 'OSC Show Control',
        name: 'QLab Go',
        command: '/go',
        lineEnding: LineEnding.none,
      ),
      ConsoleMacro(
        id: 'osc-qlab-panic',
        group: 'OSC Show Control',
        name: 'QLab Panic',
        command: '/panic',
        lineEnding: LineEnding.none,
      ),
      ConsoleMacro(
        id: 'osc-eos-go',
        group: 'OSC Show Control',
        name: 'ETC Eos Go',
        command: '/eos/key/go_0 1',
        lineEnding: LineEnding.none,
      ),
      ConsoleMacro(
        id: 'osc-eos-ping',
        group: 'OSC Show Control',
        name: 'ETC Eos Ping',
        command: '/eos/ping',
        lineEnding: LineEnding.none,
      ),
      ConsoleMacro(
        id: 'osc-audio-fader-0db',
        group: 'OSC Show Control',
        name: 'Audio Fader 0 dB',
        command: '/ch/01/mix/fader 0.75',
        lineEnding: LineEnding.none,
      ),
      ConsoleMacro(
        id: 'osc-audio-mute-ch1',
        group: 'OSC Show Control',
        name: 'Mute Channel 1',
        command: '/ch/01/mix/on 0',
        lineEnding: LineEnding.none,
      ),
    ];
  }

  static const String appId = 'console-scout';

  MacroRepository({this.dataDirOverride});

  final String? dataDirOverride;

  Future<File> _macrosFile() async {
    final dir = SuitePaths.appDataDir(
      appId,
      dataDirOverride: dataDirOverride,
    );
    return File(p.join(dir, _fileName));
  }

  Future<File> _groupsFile() async {
    final dir = SuitePaths.appDataDir(
      appId,
      dataDirOverride: dataDirOverride,
    );
    return File(p.join(dir, _groupsFileName));
  }

  Future<List<String>> loadMacroGroups() async {
    try {
      final file = await _groupsFile();
      if (!await file.exists()) {
        return const [];
      }
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final groups = <String>[];
      final seen = <String>{};
      for (final item in decoded) {
        if (item is String) {
          final trimmed = item.trim();
          if (trimmed.isNotEmpty && seen.add(trimmed.toLowerCase())) {
            groups.add(trimmed);
          }
        }
      }
      return groups;
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveMacroGroups(List<String> groups) async {
    try {
      final file = await _groupsFile();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(groups),
        flush: true,
      );
    } catch (_) {}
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
