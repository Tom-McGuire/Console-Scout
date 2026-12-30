import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:console_scout/cli/console_scout_cli_runner.dart';
import 'package:console_scout/data/services/macro_repository.dart';
import 'package:console_scout/data/services/osc_codec.dart';
import 'package:console_scout/data/services/transports/console_transport.dart';
import 'package:console_scout/data/services/transports/serial_port_discovery.dart';
import 'package:console_scout/domain/models/console_macro.dart';
import 'package:console_scout/domain/models/serial_port_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network_suite_shared/network_suite_shared_core.dart';

class _FakePortDiscovery extends SerialPortDiscovery {
  @override
  Future<List<SerialPortInfo>> discoverPorts() async => const [
        SerialPortInfo(
          portName: '/dev/ttyUSB0',
          description: 'FT232R USB UART',
          chipset: 'FTDI USB-Serial',
          vendorId: '0403',
          productId: '6001',
        ),
      ];
}

class _InMemoryMacroRepo extends MacroRepository {
  _InMemoryMacroRepo(this._items);

  final List<ConsoleMacro> _items;

  @override
  Future<List<ConsoleMacro>> loadMacros() async => _items;
}

class _FakeSecretTransport implements ConsoleTransport {
  _FakeSecretTransport({
    required this.onWriteResponse,
    this.throwOnConnect,
  });

  final String Function(Uint8List bytes) onWriteResponse;
  final Object? throwOnConnect;

  final _rx = StreamController<Uint8List>.broadcast();
  final _err = StreamController<String>.broadcast();
  bool _connected = false;

  @override
  Stream<Uint8List> get rxStream => _rx.stream;

  @override
  Stream<String> get errorStream => _err.stream;

  @override
  bool get isConnected => _connected;

  @override
  bool get isDatagram => false;

  @override
  bool get isOsc => false;

  @override
  String get displayEndpoint => 'admin@127.0.0.1:22';

  @override
  Future<void> connect() async {
    if (throwOnConnect != null) throw throwOnConnect!;
    _connected = true;
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
  }

  @override
  Future<void> writeBytes(Uint8List bytes) async {
    final reply = onWriteResponse(bytes);
    if (reply.isNotEmpty) {
      _rx.add(Uint8List.fromList(utf8.encode(reply)));
    }
  }

  @override
  Future<void> sendBreak({
    Duration duration = const Duration(milliseconds: 250),
  }) async {}

  @override
  Future<void> dispose() async {
    _connected = false;
    await _rx.close();
    await _err.close();
  }
}

Future<({int code, Map<String, dynamic> json, String rawErr})> _runCli(
  ConsoleScoutCliRunner runner,
  List<String> args,
  StringBuffer out,
  StringBuffer err,
) async {
  out.clear();
  err.clear();
  final code = await runner.run(args);
  final decoded = jsonDecode(out.toString()) as Map<String, dynamic>;
  return (code: code, json: decoded, rawErr: err.toString());
}

void main() {
  group('ConsoleScoutCliRunner', () {
    test('version and capabilities emit valid SuiteCliEnvelope JSON', () async {
      final out = StringBuffer();
      final err = StringBuffer();
      final runner = ConsoleScoutCliRunner(
        outSink: out,
        errSink: err,
        hasTerminal: false,
      );

      final ver = await _runCli(runner, ['--json', 'version'], out, err);
      expect(ver.code, SuiteExitCode.ok);
      expect(ver.json['ok'], isTrue);
      expect(ver.json['appId'], 'console-scout');
      expect(ver.json['version'], consoleScoutVersion);

      final cap = await _runCli(runner, ['--json', 'capabilities'], out, err);
      expect(cap.code, SuiteExitCode.ok);
      expect(cap.json['ok'], isTrue);
      final data = cap.json['data'] as Map<String, dynamic>;
      expect(data['defaultControlPort'], SuiteControlPorts.consoleScout);
      expect(SuiteControlPorts.consoleScout, 44114);
    });

    test('ports lists discovered serial devices', () async {
      final out = StringBuffer();
      final err = StringBuffer();
      final runner = ConsoleScoutCliRunner(
        portDiscovery: _FakePortDiscovery(),
        outSink: out,
        errSink: err,
        hasTerminal: false,
      );

      final res = await _runCli(runner, ['--json', 'ports'], out, err);
      expect(res.code, SuiteExitCode.ok);
      final data = res.json['data'] as Map<String, dynamic>;
      expect(data['count'], 1);
      final first = (data['ports'] as List).first as Map<String, dynamic>;
      expect(first['portName'], '/dev/ttyUSB0');
      expect(first['chipset'], 'FTDI USB-Serial');
    });

    test('send over TCP matches --expect and returns SuiteCliEnvelope metrics', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final serverSub = server.listen((client) {
        final buf = StringBuffer();
        client.listen((chunk) {
          buf.write(utf8.decode(chunk, allowMalformed: true));
          if (buf.toString().contains('show version')) {
            client.write('Cisco IOS CoreSwitch-01#\r\n');
            buf.clear();
          }
        });
      });
      addTearDown(() async {
        await serverSub.cancel();
        await server.close();
      });

      final out = StringBuffer();
      final err = StringBuffer();
      final runner = ConsoleScoutCliRunner(
        outSink: out,
        errSink: err,
        hasTerminal: false,
      );

      final res = await _runCli(
        runner,
        [
          '--json',
          'send',
          '--transport',
          'tcp',
          '--host',
          '127.0.0.1',
          '--port',
          '${server.port}',
          '--cmd',
          'show version',
          '--char-delay-ms',
          '1',
          '--expect',
          r'CoreSwitch-01#',
          '--read-timeout',
          '3',
        ],
        out,
        err,
      );

      expect(res.code, SuiteExitCode.ok);
      expect(res.json['ok'], isTrue);
      final data = res.json['data'] as Map<String, dynamic>;
      expect(data['bytesSent'], 'show version\r\n'.length);
      expect((data['bytesReceived'] as int), greaterThan(0));
      expect(data['matchedExpect'], isTrue);
      expect(data['rxText'], contains('CoreSwitch-01#'));
      expect(data['replies'], isA<List>());
    });

    test('send returns SuiteExitCode.timeout when --expect does not match', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final serverSub = server.listen((client) {
        client.listen((_) {
          client.write('UNRELATED\r\n');
        });
      });
      addTearDown(() async {
        await serverSub.cancel();
        await server.close();
      });

      final out = StringBuffer();
      final err = StringBuffer();
      final runner = ConsoleScoutCliRunner(
        outSink: out,
        errSink: err,
        hasTerminal: false,
      );

      final res = await _runCli(
        runner,
        [
          '--json',
          'send',
          '--transport',
          'tcp',
          '--host',
          '127.0.0.1',
          '--port',
          '${server.port}',
          '--cmd',
          'ping',
          '--expect',
          'NEVER_MATCHES',
          '--read-timeout',
          '1',
        ],
        out,
        err,
      );

      expect(res.code, SuiteExitCode.timeout);
      expect(res.json['ok'], isFalse);
      final data = res.json['data'] as Map<String, dynamic>;
      expect(data['matchedExpect'], isFalse);
    });

    test('send redacts SSH password from rxText, replies, and errors', () async {
      const secret = 'S3cr3t!BenchPass';
      ConsoleTransportSpec? capturedSpec;

      final out = StringBuffer();
      final err = StringBuffer();
      final runner = ConsoleScoutCliRunner(
        environment: const {'MY_SSH_PW': secret},
        transportFactory: (spec) {
          capturedSpec = spec;
          return _FakeSecretTransport(
            onWriteResponse: (_) => 'auth failed for $secret\r\n',
          );
        },
        outSink: out,
        errSink: err,
        hasTerminal: false,
      );

      final res = await _runCli(
        runner,
        [
          '--json',
          'send',
          '--transport',
          'ssh',
          '--host',
          '127.0.0.1',
          '--username',
          'admin',
          '--password-env',
          'MY_SSH_PW',
          '--cmd',
          'show clock',
          '--read-timeout',
          '1',
        ],
        out,
        err,
      );

      expect(capturedSpec?.password, secret);
      expect(res.code, SuiteExitCode.ok);
      expect(out.toString(), isNot(contains(secret)));
      expect(err.toString(), isNot(contains(secret)));
      final data = res.json['data'] as Map<String, dynamic>;
      expect(data['rxText'], contains('[REDACTED]'));

      // Also verify redaction on connection error
      final failingRunner = ConsoleScoutCliRunner(
        environment: const {'MY_SSH_PW': secret},
        transportFactory: (_) => _FakeSecretTransport(
          onWriteResponse: (_) => '',
          throwOnConnect: Exception('Bad credentials: $secret'),
        ),
        outSink: out,
        errSink: err,
        hasTerminal: false,
      );
      final failRes = await _runCli(
        failingRunner,
        [
          '--json',
          'send',
          '--transport',
          'ssh',
          '--host',
          '127.0.0.1',
          '--username',
          'admin',
          '--password-env',
          'MY_SSH_PW',
          '--cmd',
          'whoami',
        ],
        out,
        err,
      );
      expect(failRes.code, SuiteExitCode.runtimeError);
      expect(out.toString(), isNot(contains(secret)));
      expect(out.toString(), contains('[REDACTED]'));
    });

    test('osc send encodes OSC 1.0 packet and decodes reply datagram', () async {
      final server = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      Uint8List? receivedPacket;
      final serverSub = server.listen((event) {
        if (event == RawSocketEvent.read) {
          final dg = server.receive();
          if (dg != null) {
            receivedPacket = Uint8List.fromList(dg.data);
            server.send(
              OscCodec.encodeLine('/eos/out/active/cue/text "Q42"'),
              dg.address,
              dg.port,
            );
          }
        }
      });
      addTearDown(() async {
        await serverSub.cancel();
        server.close();
      });

      final out = StringBuffer();
      final err = StringBuffer();
      final runner = ConsoleScoutCliRunner(
        outSink: out,
        errSink: err,
        hasTerminal: false,
      );

      final res = await _runCli(
        runner,
        [
          '--json',
          'osc',
          'send',
          '--host',
          '127.0.0.1',
          '--port',
          '${server.port}',
          '--address',
          '/eos/key/go_0',
          '--args',
          '1,0.5,"Cue 42"',
          '--wait-reply-ms',
          '1000',
          '--expect',
          'Q42',
        ],
        out,
        err,
      );

      expect(res.code, SuiteExitCode.ok);
      expect(receivedPacket, isNotNull);
      final decoded = OscCodec.decode(receivedPacket!)! as OscMessage;
      expect(decoded.address, '/eos/key/go_0');
      expect(decoded.arguments[0], 1);
      expect(decoded.arguments[1] as double, closeTo(0.5, 0.0001));
      expect(decoded.arguments[2], 'Cue 42');

      final data = res.json['data'] as Map<String, dynamic>;
      expect(data['matchedExpect'], isTrue);
      expect(data['bytesSent'], receivedPacket!.length);
      expect((data['bytesReceived'] as int), greaterThan(0));
      expect(data['rxText'], contains('/eos/out/active/cue/text "Q42"'));
      expect((data['replies'] as List), isNotEmpty);
    });

    test('macros list filters by group and macros run executes saved macro', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final serverSub = server.listen((client) {
        client.listen((_) {
          client.write('OK>\r\n');
        });
      });
      addTearDown(() async {
        await serverSub.cancel();
        await server.close();
      });

      final repo = _InMemoryMacroRepo(MacroRepository.defaultMacros());
      final out = StringBuffer();
      final err = StringBuffer();
      final runner = ConsoleScoutCliRunner(
        macroRepository: repo,
        outSink: out,
        errSink: err,
        hasTerminal: false,
      );

      final listRes = await _runCli(
        runner,
        ['--json', 'macros', 'list', '--group', 'OSC Show Control'],
        out,
        err,
      );
      expect(listRes.code, SuiteExitCode.ok);
      final listData = listRes.json['data'] as Map<String, dynamic>;
      expect(listData['count'], 6);

      final runRes = await _runCli(
        runner,
        [
          '--json',
          'macros',
          'run',
          '--macro',
          'cisco-show-version',
          '--transport',
          'tcp',
          '--host',
          '127.0.0.1',
          '--port',
          '${server.port}',
          '--expect',
          'OK>',
          '--read-timeout',
          '2',
        ],
        out,
        err,
      );
      expect(runRes.code, SuiteExitCode.ok);
      final runData = runRes.json['data'] as Map<String, dynamic>;
      expect(runData['matchedExpect'], isTrue);
      expect((runData['macro'] as Map)['id'], 'cisco-show-version');
    });
  });
}
