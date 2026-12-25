import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:console_scout/data/services/transports/console_transport.dart';

/// UDP datagram socket [ConsoleTransport].
class UdpTransport implements ConsoleTransport {
  UdpTransport({
    required this.host,
    required this.port,
    this.sourceAddress,
    this.localPort = 0,
  });

  final String host;
  final int port;
  final String? sourceAddress;
  final int localPort;

  final StreamController<Uint8List> _rxController =
      StreamController<Uint8List>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();

  RawDatagramSocket? _socket;
  StreamSubscription<RawSocketEvent>? _socketSub;
  InternetAddress? _remoteAddress;
  bool _isConnected = false;
  bool _disposed = false;

  @override
  Stream<Uint8List> get rxStream => _rxController.stream;

  @override
  Stream<String> get errorStream => _errorController.stream;

  @override
  bool get isConnected => _isConnected;

  @override
  bool get isDatagram => true;

  @override
  bool get isOsc => false;

  @override
  String get displayEndpoint => 'udp://$host:$port';

  @override
  Future<void> connect() async {
    if (_disposed) {
      throw StateError('UdpTransport has been disposed');
    }
    if (_isConnected) {
      return;
    }

    final parsed = InternetAddress.tryParse(host);
    final InternetAddress remoteAddress;
    if (parsed != null) {
      remoteAddress = parsed;
    } else {
      final resolved = await InternetAddress.lookup(host);
      if (resolved.isEmpty) {
        throw SocketException('Could not resolve host: $host');
      }
      remoteAddress = resolved.first;
    }

    final parsedSource = sourceAddress != null
        ? InternetAddress.tryParse(sourceAddress!)
        : null;
    final bindAddress = (parsedSource != null &&
            parsedSource.type == remoteAddress.type)
        ? parsedSource
        : (remoteAddress.type == InternetAddressType.IPv6
            ? InternetAddress.anyIPv6
            : InternetAddress.anyIPv4);

    final socket = await RawDatagramSocket.bind(bindAddress, localPort);
    socket.broadcastEnabled = true;

    _remoteAddress = remoteAddress;
    _socket = socket;
    _isConnected = true;

    _socketSub = socket.listen(
      (event) {
        if (event == RawSocketEvent.read) {
          Datagram? datagram = socket.receive();
          while (datagram != null) {
            if (!_rxController.isClosed && datagram.data.isNotEmpty) {
              _rxController.add(Uint8List.fromList(datagram.data));
            }
            datagram = socket.receive();
          }
        } else if (event == RawSocketEvent.closed) {
          _isConnected = false;
          _socket = null;
          _socketSub = null;
          _remoteAddress = null;
        }
      },
      onError: (Object error) {
        if (!_errorController.isClosed) {
          _errorController.add(error.toString());
        }
        unawaited(disconnect());
      },
      cancelOnError: false,
    );
  }

  @override
  Future<void> disconnect() async {
    _isConnected = false;
    _remoteAddress = null;
    await _socketSub?.cancel();
    _socketSub = null;
    final socket = _socket;
    _socket = null;
    socket?.close();
  }

  @override
  Future<void> writeBytes(Uint8List bytes) async {
    final socket = _socket;
    final remoteAddress = _remoteAddress;
    if (!_isConnected || socket == null || remoteAddress == null) {
      throw StateError('UdpTransport is not connected');
    }
    if (bytes.isEmpty) {
      return;
    }
    socket.send(bytes, remoteAddress, port);
  }

  @override
  Future<void> sendBreak({
    Duration duration = const Duration(milliseconds: 250),
  }) async {
    // UDP has no out-of-band break signal.
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await disconnect();
    await _rxController.close();
    await _errorController.close();
  }
}
