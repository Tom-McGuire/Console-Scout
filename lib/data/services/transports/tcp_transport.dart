import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:console_scout/data/services/transports/console_transport.dart';

/// Raw TCP socket [ConsoleTransport].
class TcpTransport implements ConsoleTransport {
  TcpTransport({
    required this.host,
    required this.port,
    this.sourceAddress,
    this.timeout = const Duration(seconds: 5),
  });

  final String host;
  final int port;
  final String? sourceAddress;
  final Duration timeout;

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
      throw StateError('TcpTransport has been disposed');
    }
    if (_isConnected) {
      return;
    }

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
        if (!_rxController.isClosed && data.isNotEmpty) {
          _rxController.add(data);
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
      throw StateError('TcpTransport is not connected');
    }
    if (bytes.isEmpty) {
      return;
    }
    socket.add(bytes);
    await socket.flush();
  }

  @override
  Future<void> sendBreak({
    Duration duration = const Duration(milliseconds: 250),
  }) async {
    // Raw TCP has no out-of-band break signal.
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await disconnect();
    await _rxController.close();
    await _errorController.close();
  }
}
