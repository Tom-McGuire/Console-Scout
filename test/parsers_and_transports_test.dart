import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:console_scout/data/services/paced_transmitter_service.dart';
import 'package:console_scout/data/services/session_log_service.dart';
import 'package:console_scout/data/services/transports/demo_console_transport.dart';
import 'package:console_scout/data/services/transports/telnet_transport.dart';
import 'package:console_scout/data/services/transports/udp_transport.dart';
import 'package:console_scout/domain/models/console_entry.dart';
import 'package:console_scout/domain/models/pacing_config.dart';
import 'package:console_scout/domain/models/serial_config.dart';
import 'package:console_scout/domain/models/serial_port_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DemoConsoleTransport', () {
    test('emits connect banner, show version, --More-- pagination, and RS-232 PON ACK', () async {
      final demo = DemoConsoleTransport();
      final rxBuffer = StringBuffer();
      final rxBytes = <int>[];
      final sub = demo.rxStream.listen((bytes) {
        rxBytes.addAll(bytes);
        rxBuffer.write(utf8.decode(bytes, allowMalformed: true));
      });
      addTearDown(() async {
        await sub.cancel();
        await demo.dispose();
      });

      await demo.connect();
      expect(demo.isConnected, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(rxBuffer.toString(), contains('Cisco IOS Software'));
      expect(rxBuffer.toString(), contains('CoreSwitch-01>'));

      // show version
      rxBuffer.clear();
      await demo.writeBytes(Uint8List.fromList(utf8.encode('show version\r')));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(rxBuffer.toString(), contains('WS-C2960X-24PS-L'));

      // show running-config with --More-- pagination + Space resume
      rxBuffer.clear();
      await demo.writeBytes(
        Uint8List.fromList(utf8.encode('show running-config\r')),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(rxBuffer.toString(), contains('--More--'));

      rxBuffer.clear();
      await demo.writeBytes(Uint8List.fromList([0x20])); // Space -> page 2
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(rxBuffer.toString(), contains('GigabitEthernet1/0/1'));
      expect(rxBuffer.toString(), contains('--More--'));

      rxBuffer.clear();
      await demo.writeBytes(Uint8List.fromList([0x20])); // Space -> final page
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(rxBuffer.toString(), contains('CoreSwitch-01>'));

      // Binary RS-232 \x02PON\x03 -> \x0200PON\x03
      rxBytes.clear();
      await demo.writeBytes(Uint8List.fromList([0x02, 0x50, 0x4F, 0x4E, 0x03]));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        rxBytes,
        [0x02, ...ascii.encode('00PON'), 0x03],
      );
    });
  });

  group('TelnetIacParser', () {
    test('generates WONT for DO, DONT for WILL, and unescapes IAC IAC', () {
      final parser = TelnetIacParser();

      // DO (0xFD) opt 0x01 -> WONT (0xFC) opt 0x01
      // WILL (0xFB) opt 0x03 -> DONT (0xFE) opt 0x03
      // IAC IAC (0xFF 0xFF) -> literal 0xFF
      final input = Uint8List.fromList([
        0x48, // 'H'
        0xFF, 0xFD, 0x01, // IAC DO 1
        0xFF, 0xFB, 0x03, // IAC WILL 3
        0xFF, 0xFF, // IAC IAC
        0x69, // 'i'
      ]);

      final result = parser.process(input);
      expect(result.cleanBytes, [0x48, 0xFF, 0x69]);
      expect(
        result.negotiationReplies,
        [0xFF, 0xFC, 0x01, 0xFF, 0xFE, 0x03],
      );
    });
  });

  group('SerialConfig & SerialPortInfo', () {
    test('SerialConfig.shortLabel formats baud, dataBits, parity, stopBits', () {
      expect(const SerialConfig().shortLabel, '9600 8N1');
      expect(
        const SerialConfig(
          baudRate: 115200,
          dataBits: 8,
          parity: SerialParity.even,
          stopBits: 2,
        ).shortLabel,
        '115200 8E2',
      );
      expect(
        const SerialConfig(
          baudRate: 38400,
          dataBits: 7,
          parity: SerialParity.odd,
          stopBits: 1,
        ).shortLabel,
        '38400 7O1',
      );
    });

    test('SerialPortInfo.displayLabel includes chipset or description when present', () {
      expect(
        const SerialPortInfo(portName: '/dev/ttyUSB0').displayLabel,
        '/dev/ttyUSB0',
      );
      expect(
        const SerialPortInfo(
          portName: 'COM3',
          chipset: 'FTDI FT232R',
          description: 'USB Serial Port',
        ).displayLabel,
        'COM3 — FTDI FT232R',
      );
      expect(
        const SerialPortInfo(
          portName: '/dev/ttyACM0',
          description: 'CP2102 USB to UART',
        ).displayLabel,
        '/dev/ttyACM0 — CP2102 USB to UART',
      );
    });
  });

  group('SessionLogService', () {
    test('formatAsText strips ANSI and formatAsCsv escapes fields properly', () {
      final entries = [
        ConsoleEntry(
          id: 1,
          timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5, 678),
          direction: ConsoleDirection.rx,
          rawBytes: Uint8List.fromList(utf8.encode('\x1B[32mOK, "ready"\x1B[0m')),
          text: '\x1B[32mOK, "ready"\x1B[0m',
        ),
      ];

      final textOut = SessionLogService.formatAsText(entries);
      expect(textOut, contains('[RX] OK, "ready"'));
      expect(textOut, isNot(contains('\x1B[')));

      final csvOut = SessionLogService.formatAsCsv(entries);
      expect(csvOut, startsWith('id,timestamp,direction,text,hex\n'));
      expect(csvOut, contains('"RX"'));
      expect(csvOut, contains('"OK, ""ready"""'));
    });
  });

  group('UdpTransport', () {
    test('sends whole datagram via PacedTransmitterService and receives echoed reply', () async {
      final server = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      final receivedDatagrams = <Uint8List>[];
      final serverReady = Completer<void>();

      final serverSub = server.listen((event) {
        if (event == RawSocketEvent.read) {
          final dg = server.receive();
          if (dg != null) {
            receivedDatagrams.add(Uint8List.fromList(dg.data));
            server.send(utf8.encode('ACK'), dg.address, dg.port);
            if (!serverReady.isCompleted) serverReady.complete();
          }
        }
      });

      final udp = UdpTransport(host: '127.0.0.1', port: server.port);
      final rxBytes = <int>[];
      final rxDone = Completer<void>();
      final rxSub = udp.rxStream.listen((data) {
        rxBytes.addAll(data);
        if (!rxDone.isCompleted) rxDone.complete();
      });

      final transmitter = PacedTransmitterService()..attachTransport(udp);

      addTearDown(() async {
        transmitter.dispose();
        await rxSub.cancel();
        await udp.dispose();
        await serverSub.cancel();
        server.close();
      });

      await udp.connect();
      expect(udp.isConnected, isTrue);
      expect(udp.isDatagram, isTrue);
      expect(udp.displayEndpoint, 'udp://127.0.0.1:${server.port}');

      await transmitter.sendCommand(
        'PING',
        const PacingConfig(
          interCharDelayMs: 10,
          lineEnding: LineEnding.crlf,
        ),
      );

      await serverReady.future.timeout(const Duration(seconds: 2));
      await rxDone.future.timeout(const Duration(seconds: 2));

      expect(receivedDatagrams, hasLength(1));
      expect(utf8.decode(receivedDatagrams.first), 'PING\r\n');
      expect(utf8.decode(rxBytes), 'ACK');
    });

    test('binds explicit sourceAddress on loopback and sends/receives', () async {
      final server = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      final received = Completer<Uint8List>();
      final serverSub = server.listen((event) {
        if (event == RawSocketEvent.read) {
          final dg = server.receive();
          if (dg != null) {
            if (!received.isCompleted) received.complete(Uint8List.fromList(dg.data));
            server.send(utf8.encode('OK'), dg.address, dg.port);
          }
        }
      });

      final udp = UdpTransport(
        host: '127.0.0.1',
        port: server.port,
        sourceAddress: '127.0.0.1',
      );
      final reply = Completer<String>();
      final rxSub = udp.rxStream.listen((data) {
        if (!reply.isCompleted) reply.complete(utf8.decode(data));
      });

      addTearDown(() async {
        await rxSub.cancel();
        await udp.dispose();
        await serverSub.cancel();
        server.close();
      });

      await udp.connect();
      await udp.writeBytes(Uint8List.fromList(utf8.encode('HELLO')));

      expect(utf8.decode(await received.future.timeout(const Duration(seconds: 2))), 'HELLO');
      expect(await reply.future.timeout(const Duration(seconds: 2)), 'OK');
    });
  });
}
