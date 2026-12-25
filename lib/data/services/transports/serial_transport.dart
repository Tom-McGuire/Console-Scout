import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:console_scout/data/services/transports/console_transport.dart';
import 'package:console_scout/data/services/transports/posix_serial_ffi.dart';
import 'package:console_scout/data/services/transports/win32_serial_ffi.dart';
import 'package:console_scout/domain/models/serial_config.dart';

/// Serial port [ConsoleTransport] backed by pure `dart:ffi` on Linux, macOS,
/// and Windows.
class SerialTransport implements ConsoleTransport {
  SerialTransport({
    required this.portName,
    required this.config,
  });

  final String portName;
  final SerialConfig config;

  final StreamController<Uint8List> _rxController =
      StreamController<Uint8List>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();

  PosixSerialFfi? _posix;
  Win32SerialFfi? _win32;
  Timer? _pollTimer;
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
  String get displayEndpoint => '$portName (${config.shortLabel})';

  @override
  Future<void> connect() async {
    if (_disposed) {
      throw StateError('SerialTransport has been disposed');
    }
    if (_isConnected) {
      return;
    }

    if (Platform.isLinux || Platform.isMacOS) {
      final posix = PosixSerialFfi();
      posix.openPort(portName, config);
      _posix = posix;
    } else if (Platform.isWindows) {
      final win32 = Win32SerialFfi();
      win32.openPort(portName, config);
      _win32 = win32;
    } else {
      throw UnsupportedError(
        'Serial ports are not supported on ${Platform.operatingSystem}',
      );
    }

    _isConnected = true;
    _pollTimer = Timer.periodic(const Duration(milliseconds: 15), (_) {
      _pollAvailable();
    });
  }

  void _pollAvailable() {
    if (!_isConnected || _disposed) {
      return;
    }
    try {
      final bytes = _posix?.readAvailable() ?? _win32?.readAvailable();
      if (bytes != null && bytes.isNotEmpty && !_rxController.isClosed) {
        _rxController.add(bytes);
      }
    } catch (e) {
      if (!_errorController.isClosed) {
        _errorController.add(e.toString());
      }
      unawaited(disconnect());
    }
  }

  @override
  Future<void> disconnect() async {
    _pollTimer?.cancel();
    _pollTimer = null;
    _isConnected = false;

    _posix?.closePort();
    _posix = null;
    _win32?.closePort();
    _win32 = null;
  }

  @override
  Future<void> writeBytes(Uint8List bytes) async {
    if (!_isConnected) {
      throw StateError('SerialTransport is not connected');
    }
    if (bytes.isEmpty) {
      return;
    }
    _posix?.writeBytes(bytes);
    _win32?.writeBytes(bytes);
  }

  @override
  Future<void> sendBreak({
    Duration duration = const Duration(milliseconds: 250),
  }) async {
    if (!_isConnected) {
      throw StateError('SerialTransport is not connected');
    }
    if (_posix != null) {
      _posix!.sendBreak(duration);
    } else if (_win32 != null) {
      await _win32!.sendBreak(duration);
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
