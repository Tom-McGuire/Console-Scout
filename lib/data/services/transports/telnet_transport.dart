import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:console_scout/data/services/transports/console_transport.dart';

/// Output of [TelnetIacParser.process].
class TelnetParseResult {
  const TelnetParseResult({
    required this.cleanBytes,
    required this.negotiationReplies,
  });

  final Uint8List cleanBytes;
  final Uint8List negotiationReplies;
}

enum _TelnetState {
  data,
  iac,
  negotiate,
  subnegotiate,
  subnegotiateIac,
}

/// Stateful RFC 854 Telnet IAC (`0xFF`) stream parser.
///
/// Strips Telnet command/option sequences from incoming socket data, generates
/// `DONT`/`WONT` refusal replies for unsupported options, and buffers
/// incomplete sequences across chunk boundaries without throwing.
class TelnetIacParser {
  static const int iac = 0xFF;
  static const int se = 0xF0;
  static const int brk = 0xF3;
  static const int sb = 0xFA;
  static const int will = 0xFB;
  static const int wont = 0xFC;
  static const int doCmd = 0xFD;
  static const int dont = 0xFE;

  _TelnetState _state = _TelnetState.data;
  int _pendingCmd = 0;

  /// Resets the parser state machine.
  void reset() {
    _state = _TelnetState.data;
    _pendingCmd = 0;
  }

  /// Processes an incoming [data] chunk and returns clean payload bytes along
  /// with any RFC 854 negotiation replies to send back to the server.
  TelnetParseResult process(Uint8List data) {
    final clean = BytesBuilder(copy: false);
    final replies = BytesBuilder(copy: false);

    for (final byte in data) {
      switch (_state) {
        case _TelnetState.data:
          if (byte == iac) {
            _state = _TelnetState.iac;
          } else {
            clean.addByte(byte);
          }

        case _TelnetState.iac:
          if (byte == iac) {
            // Escaped literal 0xFF.
            clean.addByte(iac);
            _state = _TelnetState.data;
          } else if (byte == will ||
              byte == wont ||
              byte == doCmd ||
              byte == dont) {
            _pendingCmd = byte;
            _state = _TelnetState.negotiate;
          } else if (byte == sb) {
            _state = _TelnetState.subnegotiate;
          } else {
            // 2-byte IAC command (e.g. NOP, DM, BRK, GA, etc.) — skip.
            _state = _TelnetState.data;
          }

        case _TelnetState.negotiate:
          // Refuse unsupported options cleanly without creating loops.
          if (_pendingCmd == will) {
            replies.add([iac, dont, byte]);
          } else if (_pendingCmd == doCmd) {
            replies.add([iac, wont, byte]);
          }
          _state = _TelnetState.data;

        case _TelnetState.subnegotiate:
          if (byte == iac) {
            _state = _TelnetState.subnegotiateIac;
          }

        case _TelnetState.subnegotiateIac:
          if (byte == se) {
            _state = _TelnetState.data;
          } else if (byte == iac) {
            // Escaped 0xFF inside subnegotiation.
            _state = _TelnetState.subnegotiate;
          } else {
            _state = _TelnetState.subnegotiate;
          }
      }
    }

    return TelnetParseResult(
      cleanBytes: clean.toBytes(),
      negotiationReplies: replies.toBytes(),
    );
  }
}

/// Telnet [ConsoleTransport] wrapping `Socket.connect` and [TelnetIacParser].
class TelnetTransport implements ConsoleTransport {
  TelnetTransport({
    required this.host,
    this.port = 23,
    this.sourceAddress,
    this.timeout = const Duration(seconds: 5),
  });

  final String host;
  final int port;
  final String? sourceAddress;
  final Duration timeout;

  final TelnetIacParser _parser = TelnetIacParser();
  final StreamController<Uint8List> _rxController =
      StreamController<Uint8List>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();

  Socket? _socket;
  StreamSubscription<Uint8List>? _socketSub;
  bool _isConnected = false;
  bool _disposed = false;

  @override
  Stream<Uint8List> get rxStream => _rxController.stream;

  @override
  Stream<String> get errorStream => _errorController.stream;

  @override
  bool get isConnected => _isConnected;

  @override
  bool get isDatagram => false;

  @override
  bool get isOsc => false;

  @override
  String get displayEndpoint => '$host:$port';

  @override
  Future<void> connect() async {
    if (_disposed) {
      throw StateError('TelnetTransport has been disposed');
    }
    if (_isConnected) {
      return;
    }

    _parser.reset();
    final bindAddr = sourceAddress != null
        ? InternetAddress.tryParse(sourceAddress!)
        : null;
    final socket = await Socket.connect(
      host,
      port,
      sourceAddress: bindAddr,
      timeout: timeout,
    );
    _socket = socket;
    _isConnected = true;

    _socketSub = socket.listen(
      (data) {
        final parsed = _parser.process(data);
        if (parsed.negotiationReplies.isNotEmpty) {
          try {
            socket.add(parsed.negotiationReplies);
          } catch (_) {
            // Ignore write errors if socket is closing.
          }
        }
        if (parsed.cleanBytes.isNotEmpty && !_rxController.isClosed) {
          _rxController.add(parsed.cleanBytes);
        }
      },
      onError: (Object error) {
        if (!_errorController.isClosed) {
          _errorController.add(error.toString());
        }
        unawaited(disconnect());
      },
      onDone: () {
        _isConnected = false;
        _socket = null;
        _socketSub = null;
      },
      cancelOnError: false,
    );
  }

  @override
  Future<void> disconnect() async {
    _isConnected = false;
    await _socketSub?.cancel();
    _socketSub = null;
    final socket = _socket;
    _socket = null;
    if (socket != null) {
      try {
        await socket.close();
      } catch (_) {
        socket.destroy();
      }
    }
  }

  @override
  Future<void> writeBytes(Uint8List bytes) async {
    final socket = _socket;
    if (!_isConnected || socket == null) {
      throw StateError('TelnetTransport is not connected');
    }
    if (bytes.isEmpty) {
      return;
    }

    // Escape literal 0xFF as IAC IAC per RFC 854.
    if (bytes.contains(TelnetIacParser.iac)) {
      final escaped = BytesBuilder(copy: false);
      for (final b in bytes) {
        if (b == TelnetIacParser.iac) {
          escaped.addByte(TelnetIacParser.iac);
          escaped.addByte(TelnetIacParser.iac);
        } else {
          escaped.addByte(b);
        }
      }
      socket.add(escaped.toBytes());
    } else {
      socket.add(bytes);
    }
    await socket.flush();
  }

  @override
  Future<void> sendBreak({
    Duration duration = const Duration(milliseconds: 250),
  }) async {
    final socket = _socket;
    if (!_isConnected || socket == null) {
      throw StateError('TelnetTransport is not connected');
    }
    socket.add(Uint8List.fromList([TelnetIacParser.iac, TelnetIacParser.brk]));
    await socket.flush();
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await disconnect();
    await _rxController.close();
    await _errorController.close();
  }
}
