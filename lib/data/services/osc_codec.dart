import 'dart:convert';
import 'dart:typed_data';

sealed class OscDecodeResult {
  const OscDecodeResult();
}

class OscMessage extends OscDecodeResult {
  const OscMessage({
    required this.address,
    this.arguments = const [],
    this.typeTags = '',
  });

  final String address;
  final List<Object?> arguments;
  final String typeTags;

  String formatReadable() {
    if (arguments.isEmpty && typeTags.isEmpty) {
      return address;
    }
    final buf = StringBuffer(address);
    for (var i = 0; i < typeTags.length; i++) {
      final tag = typeTags[i];
      final arg = i < arguments.length ? arguments[i] : null;
      buf.write(' ');
      switch (tag) {
        case 'i':
        case 'f':
        case 'h':
        case 'd':
          if (arg is double) {
            buf.write('${_formatDouble(arg)} ($tag)');
          } else {
            buf.write('$arg ($tag)');
          }
        case 's':
          buf.write('"$arg"');
        case 'b':
          final len = arg is Uint8List ? arg.length : 0;
          buf.write('<blob:$len B>');
        case 'T':
          buf.write('true (T)');
        case 'F':
          buf.write('false (F)');
        case 'N':
          buf.write('null (N)');
        case 'I':
          buf.write('impulse (I)');
        case 't':
          buf.write('timetag:$arg');
        default:
          buf.write('$arg ($tag)');
      }
    }
    return buf.toString();
  }

  static String _formatDouble(double value) {
    if (!value.isFinite) return value.toString();
    final fixed = value.toStringAsFixed(4);
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }
}

class OscBundle extends OscDecodeResult {
  const OscBundle({
    required this.timetag,
    required this.messages,
  });

  final int timetag;
  final List<OscMessage> messages;

  String formatReadable() {
    if (messages.isEmpty) return '[Bundle]';
    final inner = messages.map((m) => m.formatReadable()).join('; ');
    return '[Bundle] $inner';
  }
}

/// Zero-dependency Open Sound Control (OSC) 1.0 encoder and bounds-safe decoder.
class OscCodec {
  OscCodec._();

  static const int _maxBundleDepth = 4;
  static const List<int> _bundleHeader = [
    0x23, 0x62, 0x75, 0x6E, 0x64, 0x6C, 0x65, 0x00, // "#bundle\0"
  ];

  static final RegExp _intRegex = RegExp(r'^-?\d+$');
  static final RegExp _floatRegex = RegExp(r'^-?\d+\.\d+$');

  /// Encodes a human-typed OSC command line into a 4-byte-aligned OSC 1.0 packet.
  ///
  /// Examples:
  /// - `/go` -> address `/go`, tags `,`
  /// - `/eos/key/go_0 1` -> address `/eos/key/go_0`, tag `i`, int32 `1`
  /// - `/ch/01/mix/fader 0.75` -> tag `f`, float32 `0.75`
  /// - `/eos/newcmd "Cue 1 Enter"` -> tag `s`, string `"Cue 1 Enter"`
  /// - Explicit type prefixes supported: `i:42`, `f:1.0`, `s:123`
  static Uint8List encodeLine(String line) {
    final tokens = _tokenize(line.trim());
    var address = tokens.isEmpty ? '/' : tokens.first.value;
    if (!address.startsWith('/')) {
      address = '/$address';
    }

    final tags = StringBuffer(',');
    final argsBuilder = BytesBuilder(copy: false);

    for (var i = 1; i < tokens.length; i++) {
      final token = tokens[i];
      if (token.quoted) {
        tags.write('s');
        _writePaddedString(argsBuilder, token.value);
        continue;
      }

      final raw = token.value;
      if (raw.startsWith('i:')) {
        final parsed = int.tryParse(raw.substring(2));
        if (parsed != null) {
          tags.write('i');
          _writeInt32(argsBuilder, parsed);
          continue;
        }
      } else if (raw.startsWith('f:')) {
        final parsed = double.tryParse(raw.substring(2));
        if (parsed != null) {
          tags.write('f');
          _writeFloat32(argsBuilder, parsed);
          continue;
        }
      } else if (raw.startsWith('s:')) {
        tags.write('s');
        _writePaddedString(argsBuilder, raw.substring(2));
        continue;
      }

      if (raw == 'true' || raw == 'T') {
        tags.write('T');
      } else if (raw == 'false' || raw == 'F') {
        tags.write('F');
      } else if (raw == 'null' || raw == 'nil' || raw == 'N') {
        tags.write('N');
      } else if (_intRegex.hasMatch(raw)) {
        final parsed = int.tryParse(raw);
        if (parsed != null && parsed >= -2147483648 && parsed <= 2147483647) {
          tags.write('i');
          _writeInt32(argsBuilder, parsed);
        } else {
          tags.write('s');
          _writePaddedString(argsBuilder, raw);
        }
      } else if (_floatRegex.hasMatch(raw)) {
        final parsed = double.tryParse(raw);
        if (parsed != null && parsed.isFinite) {
          tags.write('f');
          _writeFloat32(argsBuilder, parsed);
        } else {
          tags.write('s');
          _writePaddedString(argsBuilder, raw);
        }
      } else {
        tags.write('s');
        _writePaddedString(argsBuilder, raw);
      }
    }

    final packet = BytesBuilder(copy: false);
    _writePaddedString(packet, address);
    _writePaddedString(packet, tags.toString());
    packet.add(argsBuilder.toBytes());
    return packet.toBytes();
  }

  /// Decodes an OSC 1.0 message or bundle with strict bounds checking.
  /// Returns `null` if [bytes] is not a valid OSC packet.
  static OscDecodeResult? decode(Uint8List bytes) {
    return _decodeWithDepth(bytes, 0);
  }

  /// Formats valid OSC packet bytes into a human-readable line, or returns `null`.
  static String? tryFormat(Uint8List bytes) {
    final decoded = decode(bytes);
    if (decoded is OscMessage) return decoded.formatReadable();
    if (decoded is OscBundle) return decoded.formatReadable();
    return null;
  }

  static OscDecodeResult? _decodeWithDepth(Uint8List bytes, int depth) {
    if (depth > _maxBundleDepth || bytes.length < 4) return null;

    if (_startsWithBundleHeader(bytes)) {
      return _decodeBundle(bytes, depth);
    }

    if (bytes[0] != 0x2F /* '/' */) {
      return null;
    }
    return _decodeMessage(bytes);
  }

  static bool _startsWithBundleHeader(Uint8List bytes) {
    if (bytes.length < _bundleHeader.length) return false;
    for (var i = 0; i < _bundleHeader.length; i++) {
      if (bytes[i] != _bundleHeader[i]) return false;
    }
    return true;
  }

  static OscBundle? _decodeBundle(Uint8List bytes, int depth) {
    if (bytes.length < 16) return null;
    final view = ByteData.sublistView(bytes);
    final timetag = view.getUint64(8, Endian.big);
    var offset = 16;
    final messages = <OscMessage>[];

    while (offset + 4 <= bytes.length) {
      final elementSize = view.getInt32(offset, Endian.big);
      offset += 4;
      if (elementSize < 0 || elementSize > bytes.length - offset) {
        return null;
      }
      if (elementSize == 0) continue;
      final sub = Uint8List.sublistView(bytes, offset, offset + elementSize);
      offset += elementSize;
      final decoded = _decodeWithDepth(sub, depth + 1);
      if (decoded is OscMessage) {
        messages.add(decoded);
      } else if (decoded is OscBundle) {
        messages.addAll(decoded.messages);
      }
    }

    return OscBundle(timetag: timetag, messages: messages);
  }

  static OscMessage? _decodeMessage(Uint8List bytes) {
    final addrRes = _readPaddedString(bytes, 0);
    if (addrRes == null || !addrRes.value.startsWith('/')) {
      return null;
    }
    var offset = addrRes.nextOffset;
    if (offset >= bytes.length) {
      return OscMessage(address: addrRes.value);
    }

    // Type tag string must start with ',' (0x2C).
    if (bytes[offset] != 0x2C) {
      return null;
    }
    final tagRes = _readPaddedString(bytes, offset);
    if (tagRes == null) return null;
    offset = tagRes.nextOffset;

    final typeTags = tagRes.value.length > 1 ? tagRes.value.substring(1) : '';
    final arguments = <Object?>[];
    final view = ByteData.sublistView(bytes);

    for (var i = 0; i < typeTags.length; i++) {
      final tag = typeTags[i];
      switch (tag) {
        case 'i':
          if (offset + 4 > bytes.length) return null;
          arguments.add(view.getInt32(offset, Endian.big));
          offset += 4;
        case 'f':
          if (offset + 4 > bytes.length) return null;
          arguments.add(view.getFloat32(offset, Endian.big));
          offset += 4;
        case 's':
          final strRes = _readPaddedString(bytes, offset);
          if (strRes == null) return null;
          arguments.add(strRes.value);
          offset = strRes.nextOffset;
        case 'b':
          if (offset + 4 > bytes.length) return null;
          final blobLen = view.getInt32(offset, Endian.big);
          offset += 4;
          if (blobLen < 0 || blobLen > bytes.length - offset) return null;
          final blob = Uint8List.fromList(
            Uint8List.sublistView(bytes, offset, offset + blobLen),
          );
          final padded = _align4(blobLen);
          if (padded > bytes.length - offset) return null;
          arguments.add(blob);
          offset += padded;
        case 'T':
          arguments.add(true);
        case 'F':
          arguments.add(false);
        case 'N':
          arguments.add(null);
        case 'I':
          arguments.add('impulse');
        case 'h':
          if (offset + 8 > bytes.length) return null;
          arguments.add(view.getInt64(offset, Endian.big));
          offset += 8;
        case 'd':
          if (offset + 8 > bytes.length) return null;
          arguments.add(view.getFloat64(offset, Endian.big));
          offset += 8;
        case 't':
          if (offset + 8 > bytes.length) return null;
          arguments.add(view.getUint64(offset, Endian.big));
          offset += 8;
        default:
          return null;
      }
    }

    return OscMessage(
      address: addrRes.value,
      arguments: arguments,
      typeTags: typeTags,
    );
  }

  static ({String value, int nextOffset})? _readPaddedString(
    Uint8List bytes,
    int offset,
  ) {
    if (offset < 0 || offset >= bytes.length) return null;
    var nulIndex = -1;
    for (var i = offset; i < bytes.length; i++) {
      if (bytes[i] == 0) {
        nulIndex = i;
        break;
      }
    }
    if (nulIndex < 0) return null;

    final rawLen = nulIndex - offset;
    final paddedLen = _align4(rawLen + 1);
    final nextOffset = offset + paddedLen;
    if (nextOffset > bytes.length) return null;

    final str = utf8.decode(
      Uint8List.sublistView(bytes, offset, nulIndex),
      allowMalformed: true,
    );
    return (value: str, nextOffset: nextOffset);
  }

  static void _writePaddedString(BytesBuilder builder, String value) {
    final encoded = utf8.encode(value);
    builder.add(encoded);
    builder.addByte(0);
    final total = encoded.length + 1;
    final pad = _align4(total) - total;
    for (var i = 0; i < pad; i++) {
      builder.addByte(0);
    }
  }

  static void _writeInt32(BytesBuilder builder, int value) {
    final bd = ByteData(4)..setInt32(0, value, Endian.big);
    builder.add(bd.buffer.asUint8List());
  }

  static void _writeFloat32(BytesBuilder builder, double value) {
    final bd = ByteData(4)..setFloat32(0, value, Endian.big);
    builder.add(bd.buffer.asUint8List());
  }

  static int _align4(int len) => (len + 3) & ~3;

  static List<({String value, bool quoted})> _tokenize(String input) {
    final tokens = <({String value, bool quoted})>[];
    var i = 0;
    final n = input.length;

    while (i < n) {
      while (i < n && input.codeUnitAt(i) <= 0x20) {
        i++;
      }
      if (i >= n) break;

      final ch = input[i];
      if (ch == '"' || ch == "'") {
        final quote = ch;
        i++;
        final buf = StringBuffer();
        while (i < n && input[i] != quote) {
          if (input[i] == r'\' && i + 1 < n) {
            i++;
          }
          buf.write(input[i]);
          i++;
        }
        if (i < n && input[i] == quote) {
          i++;
        }
        tokens.add((value: buf.toString(), quoted: true));
      } else {
        final start = i;
        while (i < n && input.codeUnitAt(i) > 0x20) {
          i++;
        }
        tokens.add((value: input.substring(start, i), quoted: false));
      }
    }

    return tokens;
  }
}
