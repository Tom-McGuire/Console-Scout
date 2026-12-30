import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:console_scout/data/services/transports/console_transport.dart';
import 'package:dartssh2/dartssh2.dart';

/// SSH shell [ConsoleTransport] powered by `package:dartssh2`.
class SshTransport implements ConsoleTransport {
  SshTransport({
    required this.host,
    this.port = 22,
    required this.username,
    required this.password,
    this.privateKeyPem,
    this.sourceAddress,
  });

  final String host;
  final int port;
  final String username;
  final String password;
  final String? privateKeyPem;
  final String? sourceAddress;

  final StreamController<Uint8List> _rxController =
      StreamController<Uint8List>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();

  SSHClient? _client;
  SSHSession? _shell;
  StreamSubscription<Uint8List>? _stdoutSub;
  StreamSubscription<Uint8List>? _stderrSub;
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
  String get displayEndpoint => '$username@$host:$port';

  @override
  Future<void> connect() async {
    if (_disposed) {
      throw StateError('SshTransport has been disposed');
    }
    if (_isConnected) {
      return;
    }

    final bindAddr = sourceAddress != null
        ? InternetAddress.tryParse(sourceAddress!)
        : null;
    final SSHSocket socket = bindAddr != null
        ? _BoundSshSocket(
            await Socket.connect(host, port, sourceAddress: bindAddr),
          )
        : await SSHSocket.connect(host, port);
    final keyPem = privateKeyPem?.trim();
    final List<SSHIdentity>? identities =
        (keyPem != null && keyPem.isNotEmpty)
            ? SSHKeyPair.fromPem(
                keyPem,
                password.isNotEmpty ? password : null,
              )
            : null;
    final client = SSHClient(
      socket,
      username: username,
      identities: identities,
      onPasswordRequest:
          (identities == null || password.isNotEmpty) ? () => password : null,
    );

    try {
      final shell = await client.shell();
      _client = client;
      _shell = shell;
      _isConnected = true;

      _stdoutSub = shell.stdout.listen(
        (data) {
          if (!_rxController.isClosed && data.isNotEmpty) {
            _rxController.add(data);
          }
        },
        onError: (Object error) {
          if (!_errorController.isClosed) {
            _errorController.add(error.toString());
          }
        },
        onDone: () {
          unawaited(disconnect());
        },
      );

      _stderrSub = shell.stderr.listen(
        (data) {
          if (!_rxController.isClosed && data.isNotEmpty) {
            _rxController.add(data);
          }
        },
        onError: (Object error) {
          if (!_errorController.isClosed) {
            _errorController.add(error.toString());
          }
        },
      );
    } catch (_) {
      client.close();
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    _isConnected = false;
    await _stdoutSub?.cancel();
    _stdoutSub = null;
    await _stderrSub?.cancel();
    _stderrSub = null;

    _shell?.close();
    _shell = null;
    _client?.close();
    _client = null;
  }

  @override
  Future<void> writeBytes(Uint8List bytes) async {
    final shell = _shell;
    if (!_isConnected || shell == null) {
      throw StateError('SshTransport is not connected');
    }
    if (bytes.isEmpty) {
      return;
    }
    shell.stdin.add(bytes);
  }

  @override
  Future<void> sendBreak({
    Duration duration = const Duration(milliseconds: 250),
  }) async {
    // SSH interactive shell break is not exposed uniformly; send Ctrl+C (ETX).
    if (_isConnected && _shell != null) {
      _shell!.stdin.add(Uint8List.fromList([0x03]));
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await disconnect();
    await _rxController.close();
    await _errorController.close();
  }
}

class _BoundSshSocket implements SSHSocket {
  _BoundSshSocket(this._socket);

  final Socket _socket;

  @override
  Stream<Uint8List> get stream => _socket;

  @override
  StreamSink<List<int>> get sink => _socket;

  @override
  Future<void> get done => _socket.done;

  @override
  Future<void> close() => _socket.close();

  @override
  void destroy() => _socket.destroy();

  @override
  Future<void> flush() => _socket.flush();
}
