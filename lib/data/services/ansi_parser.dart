class AnsiSegment {
  const AnsiSegment({
    required this.text,
    this.fgColorIndex,
    this.bgColorIndex,
    this.bold = false,
    this.dim = false,
    this.underline = false,
    this.inverse = false,
  });

  final String text;
  final int? fgColorIndex;
  final int? bgColorIndex;
  final bool bold;
  final bool dim;
  final bool underline;
  final bool inverse;
}

class _AnsiState {
  int? fgColorIndex;
  int? bgColorIndex;
  bool bold = false;
  bool dim = false;
  bool underline = false;
  bool inverse = false;

  void reset() {
    fgColorIndex = null;
    bgColorIndex = null;
    bold = false;
    dim = false;
    underline = false;
    inverse = false;
  }

  AnsiSegment segment(String text) {
    return AnsiSegment(
      text: text,
      fgColorIndex: fgColorIndex,
      bgColorIndex: bgColorIndex,
      bold: bold,
      dim: dim,
      underline: underline,
      inverse: inverse,
    );
  }
}

class AnsiParser {
  AnsiParser._();

  static final RegExp _ansiStripRegex = RegExp(
    r'\x1B(?:\[[0-?]*[ -/]*[@-~]|\][^\x07\x1B]*(?:\x07|\x1B\\)|[@-Z\\-_])',
  );

  static String stripAnsi(String input) {
    if (!input.contains('\x1B')) return input;
    var stripped = input.replaceAll(_ansiStripRegex, '');
    // Also remove any trailing truncated ESC sequence.
    final escIndex = stripped.indexOf('\x1B');
    if (escIndex >= 0) {
      final tail = stripped.substring(escIndex);
      if (tail.startsWith('\x1B[') || tail.startsWith('\x1B]') || tail.length == 1) {
        stripped = stripped.substring(0, escIndex);
      }
    }
    return stripped;
  }

  static List<AnsiSegment> parse(String input) {
    if (input.isEmpty) return const [];
    if (!input.contains('\x1B')) {
      return [AnsiSegment(text: input)];
    }

    final segments = <AnsiSegment>[];
    final state = _AnsiState();
    final buffer = StringBuffer();

    void flush() {
      if (buffer.isNotEmpty) {
        segments.add(state.segment(buffer.toString()));
        buffer.clear();
      }
    }

    var i = 0;
    while (i < input.length) {
      final code = input.codeUnitAt(i);
      if (code != 0x1B) {
        buffer.writeCharCode(code);
        i += 1;
        continue;
      }

      // ESC at end of string: ignore safely without throwing.
      if (i + 1 >= input.length) {
        break;
      }

      final next = input.codeUnitAt(i + 1);
      if (next == 0x5B) {
        // CSI sequence: ESC [ <params 0x30-0x3F>* <interm 0x20-0x2F>* <final 0x40-0x7E>
        var j = i + 2;
        while (j < input.length) {
          final c = input.codeUnitAt(j);
          if (c >= 0x40 && c <= 0x7E) {
            break;
          }
          if ((c >= 0x30 && c <= 0x3F) || (c >= 0x20 && c <= 0x2F)) {
            j += 1;
          } else {
            // Malformed byte inside CSI sequence.
            j = -1;
            break;
          }
        }

        if (j < 0) {
          // Malformed CSI: skip ESC [ and continue safely.
          i += 2;
          continue;
        }
        if (j >= input.length) {
          // Truncated CSI at end of input: stop cleanly.
          break;
        }

        final finalByte = input.codeUnitAt(j);
        if (finalByte == 0x6D) {
          // 'm' -> SGR
          flush();
          final paramStr = input.substring(i + 2, j);
          _applySgr(paramStr, state);
        }
        // Skip all CSI sequences (SGR or cursor/erase) from visible text.
        i = j + 1;
        continue;
      }

      if (next == 0x5D) {
        // OSC sequence: ESC ] ... (BEL 0x07 or ST ESC \)
        var j = i + 2;
        var found = false;
        while (j < input.length) {
          final c = input.codeUnitAt(j);
          if (c == 0x07) {
            i = j + 1;
            found = true;
            break;
          }
          if (c == 0x1B && j + 1 < input.length && input.codeUnitAt(j + 1) == 0x5C) {
            i = j + 2;
            found = true;
            break;
          }
          j += 1;
        }
        if (!found) {
          // Truncated OSC at end of input.
          break;
        }
        continue;
      }

      // Two-byte ESC sequence.
      i += 2;
    }

    flush();
    return segments;
  }

  static void _applySgr(String paramStr, _AnsiState state) {
    if (paramStr.isEmpty) {
      state.reset();
      return;
    }

    final parts = paramStr.split(';');
    for (final part in parts) {
      final code = part.isEmpty ? 0 : int.tryParse(part);
      if (code == null) continue;

      if (code == 0) {
        state.reset();
      } else if (code == 1) {
        state.bold = true;
      } else if (code == 2) {
        state.dim = true;
      } else if (code == 4) {
        state.underline = true;
      } else if (code == 7) {
        state.inverse = true;
      } else if (code == 22) {
        state.bold = false;
        state.dim = false;
      } else if (code == 24) {
        state.underline = false;
      } else if (code == 27) {
        state.inverse = false;
      } else if (code >= 30 && code <= 37) {
        state.fgColorIndex = code - 30;
      } else if (code == 39) {
        state.fgColorIndex = null;
      } else if (code >= 90 && code <= 97) {
        state.fgColorIndex = code - 90 + 8;
      } else if (code >= 40 && code <= 47) {
        state.bgColorIndex = code - 40;
      } else if (code == 49) {
        state.bgColorIndex = null;
      } else if (code >= 100 && code <= 107) {
        state.bgColorIndex = code - 100 + 8;
      }
    }
  }
}
