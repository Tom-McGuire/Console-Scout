enum LineEnding {
  cr('CR (\\r)', '\\r', [0x0D]),
  lf('LF (\\n)', '\\n', [0x0A]),
  crlf('CRLF (\\r\\n)', '\\r\\n', [0x0D, 0x0A]),
  none('None', 'None', []);

  const LineEnding(this.label, this.shortLabel, this.bytes);

  final String label;
  final String shortLabel;
  final List<int> bytes;
}

class PacingConfig {
  const PacingConfig({
    this.interCharDelayMs = 10,
    this.interLineDelayMs = 150,
    this.lineEnding = LineEnding.crlf,
    this.hexEscapeEnabled = false,
    this.waitForPrompt = false,
    this.promptPattern = r'[#>$]\s*$',
    this.autoPagerEnabled = false,
  });

  static const List<int> interCharPresetsMs = [0, 2, 5, 10, 25, 50, 100];

  final int interCharDelayMs;
  final int interLineDelayMs;
  final LineEnding lineEnding;
  final bool hexEscapeEnabled;
  final bool waitForPrompt;
  final String promptPattern;
  final bool autoPagerEnabled;

  PacingConfig copyWith({
    int? interCharDelayMs,
    int? interLineDelayMs,
    LineEnding? lineEnding,
    bool? hexEscapeEnabled,
    bool? waitForPrompt,
    String? promptPattern,
    bool? autoPagerEnabled,
  }) {
    return PacingConfig(
      interCharDelayMs: interCharDelayMs ?? this.interCharDelayMs,
      interLineDelayMs: interLineDelayMs ?? this.interLineDelayMs,
      lineEnding: lineEnding ?? this.lineEnding,
      hexEscapeEnabled: hexEscapeEnabled ?? this.hexEscapeEnabled,
      waitForPrompt: waitForPrompt ?? this.waitForPrompt,
      promptPattern: promptPattern ?? this.promptPattern,
      autoPagerEnabled: autoPagerEnabled ?? this.autoPagerEnabled,
    );
  }
}
