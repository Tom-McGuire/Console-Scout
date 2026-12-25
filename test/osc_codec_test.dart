import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:console_scout/data/services/osc_codec.dart';
import 'package:console_scout/data/services/paced_transmitter_service.dart';
import 'package:console_scout/data/services/transports/osc_transport.dart';
import 'package:console_scout/domain/models/pacing_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OscCodec', () {
    test('encodes and decodes no-arg message with 4-byte alignment', () {
      final bytes = OscCodec.encodeLine('/go');
      expect(bytes.length % 4, 0);
      final decoded = OscCodec.decode(bytes);
      expect(decoded, isA<OscMessage>());
      final msg = decoded! as OscMessage;
      expect(msg.address, '/go');
      expect(msg.typeTags, isEmpty);
      expect(msg.arguments, isEmpty);
      expect(OscCodec.tryFormat(bytes), '/go');
    });

    test('round-trips int32, float32, quoted string, bool, and null', () {
      final bytes = OscCodec.encodeLine(
        '/eos/newcmd 42 0.75 "Cue 1 Enter" true false null',
      );
      expect(bytes.length % 4, 0);

      final decoded = OscCodec.decode(bytes) as OscMessage?;
      expect(decoded, isNotNull);
      expect(decoded!.address, '/eos/newcmd');
      expect(decoded.typeTags, 'ifsTFN');
      expect(decoded.arguments[0], 42);
      expect(decoded.arguments[1] as double, closeTo(0.75, 0.0001));
      expect(decoded.arguments[2], 'Cue 1 Enter');
      expect(decoded.arguments[3], true);
      expect(decoded.arguments[4], false);
      expect(decoded.arguments[5], isNull);

      final formatted = OscCodec.tryFormat(bytes);
      expect(formatted, contains('/eos/newcmd'));
      expect(formatted, contains('42 (i)'));
      expect(formatted, contains('0.75 (f)'));
      expect(formatted, contains('"Cue 1 Enter"'));
    });

    test('supports explicit type prefixes i:, f:, s:', () {
      final bytes = OscCodec.encodeLine('/test i:7 f:2 s:123');
      final msg = OscCodec.decode(bytes)! as OscMessage;
      expect(msg.typeTags, 'ifs');
      expect(msg.arguments[0], 7);
      expect(msg.arguments[1] as double, closeTo(2.0, 0.0001));
      expect(msg.arguments[2], '123');
    });

    test('normalizes missing leading slash', () {
      final bytes = OscCodec.encodeLine('panic');
      final msg = OscCodec.decode(bytes)! as OscMessage;
      expect(msg.address, '/panic');
    });

    test('decodes OSC #bundle packets', () {
      final msg1 = OscCodec.encodeLine('/go');
      final msg2 = OscCodec.encodeLine('/cue/1/start');
      final builder = BytesBuilder(copy: false)
        ..add('#bundle\x00'.codeUnits)
        ..add(Uint8List(8)); // immediate timetag
      for (final m in [msg1, msg2]) {
        final len = ByteData(4)..setInt32(0, m.length, Endian.big);
        builder
          ..add(len.buffer.asUint8List())
          ..add(m);
      }

      final decoded = OscCodec.decode(builder.toBytes());
      expect(decoded, isA<OscBundle>());
      final bundle = decoded! as OscBundle;
      expect(bundle.messages, hasLength(2));
      expect(bundle.formatReadable(), '[Bundle] /go; /cue/1/start');
    });
  });

  group('OscTransport', () {
    test('sends binary OSC packet via PacedTransmitterService and decodes reply', () async {
      final server = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
      final receivedPacket = Completer<Uint8List>();
      final serverSub = server.listen((event) {
        if (event == RawSocketEvent.read) {
          final dg = server.receive();
          if (dg != null) {
            if (!receivedPacket.isCompleted) {
              receivedPacket.complete(Uint8List.fromList(dg.data));
            }
            server.send(
              OscCodec.encodeLine('/eos/out/active/cue/text "Q1"'),
              dg.address,
              dg.port,
            );
          }
        }
      });

      final osc = OscTransport(
        host: '127.0.0.1',
        port: server.port,
        sourceAddress: '127.0.0.1',
      );
      final reply = Completer<Uint8List>();
      final rxSub = osc.rxStream.listen((data) {
        if (!reply.isCompleted) reply.complete(data);
      });
      final transmitter = PacedTransmitterService()..attachTransport(osc);

      addTearDown(() async {
        transmitter.dispose();
        await rxSub.cancel();
        await osc.dispose();
        await serverSub.cancel();
        server.close();
      });

      await osc.connect();
      expect(osc.isOsc, isTrue);
      expect(osc.isDatagram, isTrue);
      expect(osc.displayEndpoint, 'osc://127.0.0.1:${server.port}');

      await transmitter.sendCommand(
        '/eos/key/go_0 1',
        const PacingConfig(interCharDelayMs: 10, lineEnding: LineEnding.crlf),
      );

      final got = await receivedPacket.future.timeout(const Duration(seconds: 2));
      final gotMsg = OscCodec.decode(got) as OscMessage?;
      expect(gotMsg, isNotNull);
      expect(gotMsg!.address, '/eos/key/go_0');
      expect(gotMsg.arguments, [1]);

      final replyBytes = await reply.future.timeout(const Duration(seconds: 2));
      expect(
        OscCodec.tryFormat(replyBytes),
        '/eos/out/active/cue/text "Q1"',
      );
    });
  });
}
