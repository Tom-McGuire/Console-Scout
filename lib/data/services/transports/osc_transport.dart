import 'dart:typed_data';

import 'package:console_scout/data/services/transports/console_transport.dart';
import 'package:console_scout/data/services/transports/udp_transport.dart';

/// OSC (Open Sound Control 1.0) over UDP [ConsoleTransport].
class OscTransport implements ConsoleTransport {
  OscTransport({
    required this.host,
    required this.port,
    this.sourceAddress,
    this.localPort = 0,
  }) : _udp = UdpTransport(
          host: host,
          port: port,
          sourceAddress: sourceAddress,
          localPort: localPort,
        );

  final String host;
  final int port;
  final String? sourceAddress;
  final int localPort;
  final UdpTransport _udp;

  @override
  Stream<Uint8List> get rxStream => _udp.rxStream;

  @override
  Stream<String> get errorStream => _udp.errorStream;

  @override
  bool get isConnected => _udp.isConnected;

  @override
  bool get isDatagram => true;

  @override
  bool get isOsc => true;

  @override
  String get displayEndpoint => 'osc://$host:$port';

  @override
  Future<void> connect() => _udp.connect();

  @override
  Future<void> disconnect() => _udp.disconnect();

  @override
  Future<void> writeBytes(Uint8List bytes) => _udp.writeBytes(bytes);

  @override
  Future<void> sendBreak({
    Duration duration = const Duration(milliseconds: 250),
  }) =>
      _udp.sendBreak(duration: duration);

  @override
  Future<void> dispose() => _udp.dispose();
}
