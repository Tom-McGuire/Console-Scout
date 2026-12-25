import 'dart:typed_data';

abstract class ConsoleTransport {
  Stream<Uint8List> get rxStream;
  Stream<String> get errorStream;
  bool get isConnected;
  bool get isDatagram => false;
  bool get isOsc => false;
  String get displayEndpoint;

  Future<void> connect();
  Future<void> disconnect();
  Future<void> writeBytes(Uint8List bytes);
  Future<void> sendBreak({Duration duration = const Duration(milliseconds: 250)});
  Future<void> dispose();
}
