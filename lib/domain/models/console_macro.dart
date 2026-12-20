import 'pacing_config.dart';

class ConsoleMacro {
  const ConsoleMacro({
    required this.id,
    required this.group,
    required this.name,
    required this.command,
    this.sendImmediately = false,
    this.hexEscape = false,
    this.lineEnding = LineEnding.crlf,
  });

  final String id;
  final String group;
  final String name;
  final String command;
  final bool sendImmediately;
  final bool hexEscape;
  final LineEnding lineEnding;

  Map<String, dynamic> toJson() => {
        'id': id,
        'group': group,
        'name': name,
        'command': command,
        'sendImmediately': sendImmediately,
        'hexEscape': hexEscape,
        'lineEnding': lineEnding.name,
      };

  static ConsoleMacro? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final group = raw['group'];
    final name = raw['name'];
    final command = raw['command'];
    if (id is! String ||
        group is! String ||
        name is! String ||
        command is! String) {
      return null;
    }
    if (name.trim().isEmpty) return null;
    final lineEndingName = raw['lineEnding'];
    final ending = LineEnding.values.firstWhere(
      (e) => e.name == lineEndingName,
      orElse: () => LineEnding.crlf,
    );
    return ConsoleMacro(
      id: id,
      group: group.trim().isEmpty ? 'Custom' : group,
      name: name,
      command: command,
      sendImmediately: raw['sendImmediately'] == true,
      hexEscape: raw['hexEscape'] == true,
      lineEnding: ending,
    );
  }

  ConsoleMacro copyWith({
    String? id,
    String? group,
    String? name,
    String? command,
    bool? sendImmediately,
    bool? hexEscape,
    LineEnding? lineEnding,
  }) {
    return ConsoleMacro(
      id: id ?? this.id,
      group: group ?? this.group,
      name: name ?? this.name,
      command: command ?? this.command,
      sendImmediately: sendImmediately ?? this.sendImmediately,
      hexEscape: hexEscape ?? this.hexEscape,
      lineEnding: lineEnding ?? this.lineEnding,
    );
  }
}
