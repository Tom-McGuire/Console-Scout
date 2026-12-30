import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:args/args.dart';
import 'package:network_suite_shared/network_suite_shared_core.dart';

import '../data/services/macro_repository.dart';
import '../data/services/osc_codec.dart';
import '../data/services/paced_transmitter_service.dart';
import '../data/services/transports/console_transport.dart';
import '../data/services/transports/osc_transport.dart';
import '../data/services/transports/serial_port_discovery.dart';
import '../data/services/transports/serial_transport.dart';
import '../data/services/transports/ssh_transport.dart';
import '../data/services/transports/tcp_transport.dart';
import '../data/services/transports/telnet_transport.dart';
import '../data/services/transports/udp_transport.dart';
import '../domain/models/console_macro.dart';
import '../domain/models/pacing_config.dart';
import '../domain/models/serial_config.dart';

/// Canonical Console Scout version constant shared across CLI and Control Server.
const String consoleScoutVersion = '0.7.0+1';

/// Factory signature for building transports (injectable in unit tests).
typedef ConsoleTransportFactory = ConsoleTransport Function(
  ConsoleTransportSpec spec,
);

/// Parsed transport specification passed to [ConsoleTransportFactory].
class ConsoleTransportSpec {
  const ConsoleTransportSpec({
    required this.transport,
    this.serialPort,
    this.serialConfig = const SerialConfig(),
    this.host,
    this.port,
    this.sourceAddress,
    this.username,
    this.password,
    this.privateKeyPem,
  });

  final String transport; // serial | ssh | tcp | telnet | udp | osc
  final String? serialPort;
  final SerialConfig serialConfig;
  final String? host;
  final int? port;
  final String? sourceAddress;
  final String? username;
  final String? password;
  final String? privateKeyPem;
}

/// Pure-Dart CLI runner for **Console Scout** (`console_scout_cli`), exposing
/// serial port discovery, paced Serial/SSH/TCP/Telnet/UDP sends with `--expect`,
/// OSC 1.0 send/receive, macro listing/execution, and `gui` control commands.
class ConsoleScoutCliRunner extends SuiteCliRunner {
  ConsoleScoutCliRunner({
    SerialPortDiscovery? portDiscovery,
    MacroRepository? macroRepository,
    ConsoleTransportFactory? transportFactory,
    super.environment,
    super.outSink,
    super.errSink,
    super.hasTerminal,
  })  : _portDiscovery = portDiscovery ?? SerialPortDiscovery(),
        _macroRepository = macroRepository ?? MacroRepository(),
        _transportFactory = transportFactory ?? _defaultTransportFactory,
        _env = environment ?? Platform.environment,
        super(
          appId: 'console-scout',
          appName: 'Console Scout',
          version: consoleScoutVersion,
          executableName: 'console_scout_cli',
          description:
              'Console Scout pure-Dart CLI worker — list serial ports, send '
              'paced Serial/SSH/TCP/Telnet/UDP commands or macros, and test '
              'OSC 1.0 messages headlessly.',
          defaultControlPort: SuiteControlPorts.consoleScout,
          supportedModes: const ['headless', 'connect'],
        ) {
    addCommand(_PortsCommand(_portDiscovery));
    addCommand(_SendCommand(_transportFactory, _env));
    addCommand(_OscCommand(_transportFactory, _env));
    addCommand(_MacrosCommand(_macroRepository, _transportFactory, _env));
    addCommand(_GuiCommand());
  }

  final SerialPortDiscovery _portDiscovery;
  final MacroRepository _macroRepository;
  final ConsoleTransportFactory _transportFactory;
  final Map<String, String> _env;

  static ConsoleTransport _defaultTransportFactory(ConsoleTransportSpec spec) {
    switch (spec.transport) {
      case 'serial':
        return SerialTransport(
          portName: spec.serialPort!,
          config: spec.serialConfig,
        );
      case 'tcp':
        return TcpTransport(
          host: spec.host!,
          port: spec.port!,
          sourceAddress: spec.sourceAddress,
        );
      case 'telnet':
        return TelnetTransport(
          host: spec.host!,
          port: spec.port!,
          sourceAddress: spec.sourceAddress,
        );
      case 'udp':
        return UdpTransport(
          host: spec.host!,
          port: spec.port!,
          sourceAddress: spec.sourceAddress,
        );
      case 'osc':
        return OscTransport(
          host: spec.host!,
          port: spec.port!,
          sourceAddress: spec.sourceAddress,
        );
      case 'ssh':
        return SshTransport(
          host: spec.host!,
          port: spec.port!,
          username: spec.username ?? '',
          password: spec.password ?? '',
          privateKeyPem: spec.privateKeyPem,
          sourceAddress: spec.sourceAddress,
        );
      default:
        throw SuiteCliException(
          exitCode: SuiteExitCode.usageError,
          code: 'INVALID_TRANSPORT',
          message: 'Unsupported transport: "${spec.transport}".',
        );
    }
  }
}

/// Redacts occurrences of [secret] (if non-empty) from [input].
String redactSecret(String input, String? secret) {
  if (secret == null || secret.isEmpty) return input;
  return input.replaceAll(secret, '[REDACTED]');
}

void _addTransportOptions(ArgParser parser, {bool includeOsc = false}) {
  final allowed = includeOsc
      ? const ['serial', 'ssh', 'tcp', 'telnet', 'udp', 'osc']
      : const ['serial', 'ssh', 'tcp', 'telnet', 'udp'];
  parser
    ..addOption(
      'transport',
      allowed: allowed,
      mandatory: true,
      help: 'Transport protocol (${allowed.join('|')}).',
    )
    ..addOption(
      'host',
      help: 'Target IP or hostname (for ssh/tcp/telnet/udp/osc).',
    )
    ..addOption(
      'port',
      help: 'Target TCP/UDP port number.',
    )
    ..addOption(
      'source-ip',
      help: 'Optional local source IPv4/IPv6 address to bind.',
    )
    ..addOption(
      'serial-port',
      help: 'Serial device path/name (e.g. /dev/ttyUSB0 or COM3).',
    )
    ..addOption(
      'baud',
      defaultsTo: '9600',
      help: 'Serial baud rate.',
    )
    ..addOption(
      'data-bits',
      defaultsTo: '8',
      allowed: const ['7', '8'],
      help: 'Serial data bits (7 or 8).',
    )
    ..addOption(
      'parity',
      defaultsTo: 'none',
      allowed: const ['none', 'even', 'odd'],
      help: 'Serial parity (none, even, odd).',
    )
    ..addOption(
      'stop-bits',
      defaultsTo: '1',
      allowed: const ['1', '2'],
      help: 'Serial stop bits (1 or 2).',
    )
    ..addOption(
      'flow-control',
      defaultsTo: 'none',
      allowed: const ['none', 'rtscts', 'xonxoff'],
      help: 'Serial flow control (none, rtscts, xonxoff).',
    )
    ..addOption(
      'username',
      abbr: 'u',
      help: 'SSH username.',
    )
    ..addOption(
      'password-env',
      help: 'Environment variable holding the SSH password (never logged).',
    )
    ..addOption(
      'key',
      help: 'Path to an SSH private key file (PEM).',
    );
}

int _defaultPortForTransport(String transport) {
  return switch (transport) {
    'ssh' => 22,
    'telnet' => 23,
    'tcp' => 4352,
    'udp' => 5000,
    'osc' => 8000,
    _ => 23,
  };
}

int _parseIntOption(String? raw, String flagName, {int? min, int? max}) {
  final parsed = int.tryParse((raw ?? '').trim());
  if (parsed == null) {
    throw SuiteCliException(
      exitCode: SuiteExitCode.usageError,
      code: 'INVALID_ARGUMENT',
      message: 'Invalid integer value for --$flagName: "$raw".',
    );
  }
  if (min != null && parsed < min) {
    throw SuiteCliException(
      exitCode: SuiteExitCode.usageError,
      code: 'INVALID_ARGUMENT',
      message: '--$flagName must be >= $min (got $parsed).',
    );
  }
  if (max != null && parsed > max) {
    throw SuiteCliException(
      exitCode: SuiteExitCode.usageError,
      code: 'INVALID_ARGUMENT',
      message: '--$flagName must be <= $max (got $parsed).',
    );
  }
  return parsed;
}

LineEnding _parseLineEnding(String raw) {
  return switch (raw.toLowerCase()) {
    'cr' => LineEnding.cr,
    'lf' => LineEnding.lf,
    'crlf' => LineEnding.crlf,
    'none' => LineEnding.none,
    _ => throw SuiteCliException(
        exitCode: SuiteExitCode.usageError,
        code: 'INVALID_ARGUMENT',
        message: 'Invalid --line-ending "$raw" (use cr, lf, crlf, or none).',
      ),
  };
}

ConsoleTransportSpec _buildTransportSpec(
  ArgResults res,
  SuiteCliRunner runner,
  Map<String, String> env,
) {
  final transport = res.option('transport')!;
  final sourceIp = res.option('source-ip')?.trim().isNotEmpty == true
      ? res.option('source-ip')!.trim()
      : runner.adapterIp;

  if (transport == 'serial') {
    final serialPort = res.option('serial-port')?.trim();
    if (serialPort == null || serialPort.isEmpty) {
      throw const SuiteCliException(
        exitCode: SuiteExitCode.usageError,
        code: 'MISSING_OPTION',
        message: '--serial-port is required when --transport=serial.',
      );
    }
    final baud = _parseIntOption(res.option('baud'), 'baud', min: 110);
    final dataBits =
        _parseIntOption(res.option('data-bits'), 'data-bits', min: 7, max: 8);
    final stopBits =
        _parseIntOption(res.option('stop-bits'), 'stop-bits', min: 1, max: 2);
    final parity = switch (res.option('parity')) {
      'even' => SerialParity.even,
      'odd' => SerialParity.odd,
      _ => SerialParity.none,
    };
    final flowControl = switch (res.option('flow-control')) {
      'rtscts' => SerialFlowControl.rtsCts,
      'xonxoff' => SerialFlowControl.xonXoff,
      _ => SerialFlowControl.none,
    };
    return ConsoleTransportSpec(
      transport: transport,
      serialPort: serialPort,
      serialConfig: SerialConfig(
        baudRate: baud,
        dataBits: dataBits,
        parity: parity,
        stopBits: stopBits,
        flowControl: flowControl,
      ),
    );
  }

  final host = res.option('host')?.trim();
  if (host == null || host.isEmpty) {
    throw SuiteCliException(
      exitCode: SuiteExitCode.usageError,
      code: 'MISSING_OPTION',
      message: '--host is required when --transport=$transport.',
    );
  }

  final portRaw = res.option('port');
  final port = portRaw != null && portRaw.trim().isNotEmpty
      ? _parseIntOption(portRaw, 'port', min: 1, max: 65535)
      : _defaultPortForTransport(transport);

  String? password;
  String? privateKeyPem;
  String? username;

  if (transport == 'ssh') {
    username = res.option('username')?.trim() ?? '';
    if (username.isEmpty) {
      throw const SuiteCliException(
        exitCode: SuiteExitCode.usageError,
        code: 'MISSING_OPTION',
        message: '--username is required when --transport=ssh.',
      );
    }
    final passwordEnv = res.option('password-env')?.trim();
    if (passwordEnv != null && passwordEnv.isNotEmpty) {
      password = env[passwordEnv];
      if (password == null) {
        throw SuiteCliException(
          exitCode: SuiteExitCode.usageError,
          code: 'MISSING_ENV',
          message:
              'Environment variable "$passwordEnv" specified by --password-env is not set.',
        );
      }
    }
    final keyPath = res.option('key')?.trim();
    if (keyPath != null && keyPath.isNotEmpty) {
      final keyFile = File(keyPath);
      if (!keyFile.existsSync()) {
        throw SuiteCliException(
          exitCode: SuiteExitCode.usageError,
          code: 'FILE_NOT_FOUND',
          message: 'SSH private key file not found: $keyPath',
        );
      }
      privateKeyPem = keyFile.readAsStringSync();
    }
  }

  return ConsoleTransportSpec(
    transport: transport,
    host: host,
    port: port,
    sourceAddress: sourceIp,
    username: username,
    password: password,
    privateKeyPem: privateKeyPem,
  );
}

Future<Map<String, dynamic>> _executePacedExchange({
  required ConsoleTransport transport,
  required ConsoleTransportSpec spec,
  required String? singleCommand,
  required String? scriptText,
  required PacingConfig pacingConfig,
  required String? expectPattern,
  required Duration readTimeout,
}) async {
  RegExp? expectRegex;
  if (expectPattern != null && expectPattern.isNotEmpty) {
    try {
      expectRegex = RegExp(expectPattern, multiLine: true);
    } catch (e) {
      throw SuiteCliException(
        exitCode: SuiteExitCode.usageError,
        code: 'INVALID_REGEX',
        message: 'Invalid --expect regular expression "$expectPattern": $e',
      );
    }
  }

  var bytesSent = 0;
  var bytesReceived = 0;
  final rxChunks = <Uint8List>[];
  final replies = <String>[];
  final rxTextBuf = StringBuffer();
  final expectMatched = Completer<void>();
  var matchedExpect = expectRegex == null;

  final transmitter = PacedTransmitterService(
    onTxBytes: (bytes) {
      bytesSent += bytes.length;
    },
  );

  final rxSub = transport.rxStream.listen((chunk) {
    if (chunk.isEmpty) return;
    bytesReceived += chunk.length;
    rxChunks.add(chunk);

    final formatted = transport.isOsc
        ? (OscCodec.tryFormat(chunk) ?? utf8.decode(chunk, allowMalformed: true))
        : utf8.decode(chunk, allowMalformed: true);
    final sanitized = redactSecret(formatted, spec.password);
    replies.add(sanitized);
    rxTextBuf.write(sanitized);
    if (transport.isOsc && !sanitized.endsWith('\n')) {
      rxTextBuf.write('\n');
    }

    transmitter.notifyRxText(rxTextBuf.toString(), pacingConfig);

    if (expectRegex != null &&
        !expectMatched.isCompleted &&
        expectRegex.hasMatch(rxTextBuf.toString())) {
      matchedExpect = true;
      expectMatched.complete();
    }
  });

  final errors = <String>[];
  final errSub = transport.errorStream.listen((err) {
    errors.add(redactSecret(err, spec.password));
  });

  try {
    await transport.connect();
    transmitter.attachTransport(transport);

    if (scriptText != null) {
      await transmitter.sendMultiLine(scriptText, pacingConfig);
    } else if (singleCommand != null) {
      await transmitter.sendCommand(singleCommand, pacingConfig);
    }

    if (expectRegex != null && !expectMatched.isCompleted) {
      try {
        await expectMatched.future.timeout(readTimeout);
      } on TimeoutException {
        matchedExpect = false;
      }
    } else if (expectRegex == null && readTimeout > Duration.zero) {
      // Wait up to readTimeout (or short settle once data arrives for fast replies).
      final deadline = DateTime.now().add(readTimeout);
      var lastCount = bytesReceived;
      while (DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (bytesReceived > 0 && bytesReceived == lastCount) {
          break;
        }
        lastCount = bytesReceived;
      }
    }

    final rxText = redactSecret(rxTextBuf.toString(), spec.password);
    return {
      'transport': spec.transport,
      'endpoint': redactSecret(transport.displayEndpoint, spec.password),
      'bytesSent': bytesSent,
      'bytesReceived': bytesReceived,
      'matchedExpect': matchedExpect,
      if (expectPattern != null && expectPattern.isNotEmpty)
        'expect': expectPattern,
      'rxText': rxText,
      'replies': replies,
      if (errors.isNotEmpty) 'errors': errors,
    };
  } finally {
    transmitter.abort();
    transmitter.dispose();
    await rxSub.cancel();
    await errSub.cancel();
    await transport.disconnect();
    await transport.dispose();
  }
}

// =============================================================================
// ports
// =============================================================================

class _PortsCommand extends SuiteCliCommand {
  _PortsCommand(this._discovery);

  final SerialPortDiscovery _discovery;

  @override
  String get name => 'ports';

  @override
  String get description => 'List discovered host serial / USB-serial ports.';

  @override
  Future<int> run() async {
    final ports = await _discovery.discoverPorts();
    final rows = ports
        .map(
          (p) => {
            'portName': p.portName,
            'displayLabel': p.displayLabel,
            if (p.chipset.isNotEmpty) 'chipset': p.chipset,
            if (p.description.isNotEmpty) 'description': p.description,
            if (p.vendorId.isNotEmpty) 'vendorId': p.vendorId,
            if (p.productId.isNotEmpty) 'productId': p.productId,
          },
        )
        .toList(growable: false);

    return emitSuccess(
      {
        'count': rows.length,
        'ports': rows,
      },
      tableRenderer: (_) {
        if (rows.isEmpty) return 'No serial ports discovered.';
        final buf = StringBuffer();
        buf.writeln('${'PORT'.padRight(20)} LABEL');
        buf.writeln('-' * 60);
        for (final row in rows) {
          buf.writeln(
            '${(row['portName'] as String).padRight(20)} ${row['displayLabel']}',
          );
        }
        return buf.toString().trimRight();
      },
    );
  }
}

// =============================================================================
// send
// =============================================================================

class _SendCommand extends SuiteCliCommand {
  _SendCommand(this._transportFactory, this._env) {
    _addTransportOptions(argParser);
    argParser
      ..addOption(
        'cmd',
        help: 'Single command line to transmit.',
      )
      ..addOption(
        'script',
        help: 'Path to a multi-line script file to transmit line-by-line.',
      )
      ..addOption(
        'char-delay-ms',
        defaultsTo: '0',
        help: 'Inter-character pacing delay in milliseconds.',
      )
      ..addOption(
        'line-delay-ms',
        defaultsTo: '50',
        help: 'Inter-line pacing delay in milliseconds.',
      )
      ..addOption(
        'line-ending',
        defaultsTo: 'crlf',
        allowed: const ['cr', 'lf', 'crlf', 'none'],
        help: 'Line ending appended to each line (cr, lf, crlf, none).',
      )
      ..addFlag(
        'hex',
        negatable: false,
        help: r'Enable hex escape parsing (e.g. \x02PON\x03 or 02 50 4F 4E 03).',
      )
      ..addOption(
        'expect',
        help: 'Optional regex to wait for in received data.',
      )
      ..addOption(
        'read-timeout',
        defaultsTo: '5',
        help: 'Seconds to wait for device response / --expect match.',
      );
  }

  final ConsoleTransportFactory _transportFactory;
  final Map<String, String> _env;

  @override
  String get name => 'send';

  @override
  String get description =>
      'Send paced command(s) or a multi-line script over Serial, SSH, TCP, Telnet, or UDP.';

  @override
  Future<int> run() async {
    final res = argResults!;
    final cmd = res.option('cmd');
    final scriptPath = res.option('script');

    if ((cmd == null || cmd.isEmpty) &&
        (scriptPath == null || scriptPath.isEmpty)) {
      return emitFailure(
        exitCode: SuiteExitCode.usageError,
        code: 'MISSING_OPTION',
        message: 'Provide either --cmd <line> or --script <file>.',
      );
    }

    String? scriptText;
    if (scriptPath != null && scriptPath.isNotEmpty) {
      final file = File(scriptPath);
      if (!file.existsSync()) {
        return emitFailure(
          exitCode: SuiteExitCode.usageError,
          code: 'FILE_NOT_FOUND',
          message: 'Script file not found: $scriptPath',
        );
      }
      scriptText = await file.readAsString();
    }

    final spec = _buildTransportSpec(res, suiteRunner, _env);
    final charDelayMs =
        _parseIntOption(res.option('char-delay-ms'), 'char-delay-ms', min: 0);
    final lineDelayMs =
        _parseIntOption(res.option('line-delay-ms'), 'line-delay-ms', min: 0);
    final lineEnding = _parseLineEnding(res.option('line-ending')!);
    final hex = res.flag('hex');
    final expectPattern = res.option('expect');
    final readTimeoutSec =
        _parseIntOption(res.option('read-timeout'), 'read-timeout', min: 0);

    final pacing = PacingConfig(
      interCharDelayMs: charDelayMs,
      interLineDelayMs: lineDelayMs,
      lineEnding: lineEnding,
      hexEscapeEnabled: hex,
    );

    final transport = _transportFactory(spec);
    try {
      final data = await _executePacedExchange(
        transport: transport,
        spec: spec,
        singleCommand: scriptText == null ? cmd : null,
        scriptText: scriptText,
        pacingConfig: pacing,
        expectPattern: expectPattern,
        readTimeout: Duration(seconds: readTimeoutSec),
      );

      if (expectPattern != null &&
          expectPattern.isNotEmpty &&
          data['matchedExpect'] == false) {
        return emitFailure(
          exitCode: SuiteExitCode.timeout,
          code: 'EXPECT_TIMEOUT',
          message:
              'Timed out after ${readTimeoutSec}s waiting for --expect "$expectPattern".',
          data: data,
        );
      }

      return emitSuccess(data);
    } catch (e) {
      if (e is SuiteCliException) rethrow;
      return emitFailure(
        exitCode: SuiteExitCode.runtimeError,
        code: 'SEND_FAILED',
        message: redactSecret(e.toString(), spec.password),
      );
    }
  }
}

// =============================================================================
// osc send
// =============================================================================

class _OscCommand extends SuiteCliCommand {
  _OscCommand(this._transportFactory, this._env) {
    addSubcommand(_OscSendSubcommand(_transportFactory, _env));
  }

  final ConsoleTransportFactory _transportFactory;
  final Map<String, String> _env;

  @override
  String get name => 'osc';

  @override
  String get description => 'Send and inspect OSC 1.0 messages over UDP.';
}

class _OscSendSubcommand extends SuiteCliCommand {
  _OscSendSubcommand(this._transportFactory, this._env) {
    argParser
      ..addOption(
        'host',
        mandatory: true,
        help: 'Target OSC host or IP address.',
      )
      ..addOption(
        'port',
        mandatory: true,
        help: 'Target OSC UDP port.',
      )
      ..addOption(
        'address',
        mandatory: true,
        help: 'OSC address pattern (e.g. /eos/key/go_0).',
      )
      ..addOption(
        'args',
        help: 'Optional comma-separated OSC arguments (e.g. 1,0.75,"Cue 1").',
      )
      ..addOption(
        'wait-reply-ms',
        defaultsTo: '1000',
        help: 'Milliseconds to wait for incoming OSC reply datagrams.',
      )
      ..addOption(
        'source-ip',
        help: 'Optional local source IPv4/IPv6 address to bind.',
      )
      ..addOption(
        'expect',
        help: 'Optional regex to match against decoded OSC reply text.',
      );
  }

  final ConsoleTransportFactory _transportFactory;
  // ignore: unused_field
  final Map<String, String> _env;

  @override
  String get name => 'send';

  @override
  String get description => 'Send a single OSC 1.0 message and listen for replies.';

  @override
  Future<int> run() async {
    final res = argResults!;
    final host = res.option('host')!.trim();
    final port = _parseIntOption(res.option('port'), 'port', min: 1, max: 65535);
    var address = res.option('address')!.trim();
    if (!address.startsWith('/')) {
      address = '/$address';
    }
    final argsRaw = res.option('args')?.trim();
    final waitReplyMs =
        _parseIntOption(res.option('wait-reply-ms'), 'wait-reply-ms', min: 0);
    final expectPattern = res.option('expect');
    final sourceIp = res.option('source-ip')?.trim().isNotEmpty == true
        ? res.option('source-ip')!.trim()
        : suiteRunner.adapterIp;

    final line = _composeOscLine(address, argsRaw);
    final spec = ConsoleTransportSpec(
      transport: 'osc',
      host: host,
      port: port,
      sourceAddress: sourceIp,
    );

    final transport = _transportFactory(spec);
    try {
      final data = await _executePacedExchange(
        transport: transport,
        spec: spec,
        singleCommand: line,
        scriptText: null,
        pacingConfig: const PacingConfig(
          interCharDelayMs: 0,
          lineEnding: LineEnding.none,
        ),
        expectPattern: expectPattern,
        readTimeout: Duration(milliseconds: waitReplyMs),
      );
      data['address'] = address;
      data['command'] = line;

      if (expectPattern != null &&
          expectPattern.isNotEmpty &&
          data['matchedExpect'] == false) {
        return emitFailure(
          exitCode: SuiteExitCode.timeout,
          code: 'EXPECT_TIMEOUT',
          message:
              'Timed out after ${waitReplyMs}ms waiting for OSC reply matching "$expectPattern".',
          data: data,
        );
      }

      return emitSuccess(data);
    } catch (e) {
      if (e is SuiteCliException) rethrow;
      return emitFailure(
        exitCode: SuiteExitCode.runtimeError,
        code: 'OSC_SEND_FAILED',
        message: e.toString(),
      );
    }
  }

  static String _composeOscLine(String address, String? argsRaw) {
    if (argsRaw == null || argsRaw.isEmpty) return address;
    final parts = <String>[];
    final buf = StringBuffer();
    String? quote;
    for (var i = 0; i < argsRaw.length; i++) {
      final ch = argsRaw[i];
      if (quote != null) {
        buf.write(ch);
        if (ch == quote) quote = null;
      } else if (ch == '"' || ch == "'") {
        quote = ch;
        buf.write(ch);
      } else if (ch == ',') {
        final item = buf.toString().trim();
        if (item.isNotEmpty) parts.add(item);
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    final tail = buf.toString().trim();
    if (tail.isNotEmpty) parts.add(tail);
    if (parts.isEmpty) return address;
    return '$address ${parts.join(' ')}';
  }
}

// =============================================================================
// macros list | run
// =============================================================================

class _MacrosCommand extends SuiteCliCommand {
  _MacrosCommand(
    this._macroRepository,
    this._transportFactory,
    this._env,
  ) {
    addSubcommand(_MacrosListSubcommand(_macroRepository));
    addSubcommand(_MacrosRunSubcommand(_macroRepository, _transportFactory, _env));
  }

  final MacroRepository _macroRepository;
  final ConsoleTransportFactory _transportFactory;
  final Map<String, String> _env;

  @override
  String get name => 'macros';

  @override
  String get description => 'List or execute saved Console Scout macros.';
}

class _MacrosListSubcommand extends SuiteCliCommand {
  _MacrosListSubcommand(this._macroRepository) {
    argParser.addOption(
      'group',
      help: 'Filter macros by group name (case-insensitive).',
    );
  }

  final MacroRepository _macroRepository;

  @override
  String get name => 'list';

  @override
  String get description => 'List saved macros (including defaults).';

  @override
  Future<int> run() async {
    final groupFilter = argResults!.option('group')?.trim().toLowerCase();
    var macros = await _macroRepository.loadMacros();
    if (groupFilter != null && groupFilter.isNotEmpty) {
      macros = macros
          .where((m) => m.group.trim().toLowerCase() == groupFilter)
          .toList(growable: false);
    }

    final rows = macros.map((m) => m.toJson()).toList(growable: false);
    return emitSuccess(
      {
        'count': rows.length,
        'macros': rows,
      },
      tableRenderer: (_) {
        if (macros.isEmpty) return 'No matching macros found.';
        final buf = StringBuffer();
        buf.writeln(
          '${'ID'.padRight(28)} ${'GROUP'.padRight(18)} ${'NAME'.padRight(22)} COMMAND',
        );
        buf.writeln('-' * 90);
        for (final m in macros) {
          buf.writeln(
            '${m.id.padRight(28)} ${m.group.padRight(18)} ${m.name.padRight(22)} ${m.command}',
          );
        }
        return buf.toString().trimRight();
      },
    );
  }
}

class _MacrosRunSubcommand extends SuiteCliCommand {
  _MacrosRunSubcommand(
    this._macroRepository,
    this._transportFactory,
    this._env,
  ) {
    _addTransportOptions(argParser, includeOsc: true);
    argParser
      ..addOption(
        'macro',
        mandatory: true,
        help: 'Macro id or name to run.',
      )
      ..addOption(
        'char-delay-ms',
        defaultsTo: '0',
        help: 'Inter-character pacing delay in milliseconds.',
      )
      ..addOption(
        'line-delay-ms',
        defaultsTo: '50',
        help: 'Inter-line pacing delay in milliseconds.',
      )
      ..addOption(
        'expect',
        help: 'Optional regex to wait for in received data.',
      )
      ..addOption(
        'read-timeout',
        defaultsTo: '5',
        help: 'Seconds to wait for device response / --expect match.',
      );
  }

  final MacroRepository _macroRepository;
  final ConsoleTransportFactory _transportFactory;
  final Map<String, String> _env;

  @override
  String get name => 'run';

  @override
  String get description => 'Execute a saved macro by id or name.';

  @override
  Future<int> run() async {
    final res = argResults!;
    final target = res.option('macro')!.trim().toLowerCase();
    final macros = await _macroRepository.loadMacros();
    ConsoleMacro? match;
    for (final m in macros) {
      if (m.id.toLowerCase() == target || m.name.toLowerCase() == target) {
        match = m;
        break;
      }
    }
    if (match == null) {
      return emitFailure(
        exitCode: SuiteExitCode.usageError,
        code: 'MACRO_NOT_FOUND',
        message: 'No macro found matching id or name "${res.option('macro')}".',
      );
    }

    final spec = _buildTransportSpec(res, suiteRunner, _env);
    final charDelayMs =
        _parseIntOption(res.option('char-delay-ms'), 'char-delay-ms', min: 0);
    final lineDelayMs =
        _parseIntOption(res.option('line-delay-ms'), 'line-delay-ms', min: 0);
    final expectPattern = res.option('expect');
    final readTimeoutSec =
        _parseIntOption(res.option('read-timeout'), 'read-timeout', min: 0);

    final pacing = PacingConfig(
      interCharDelayMs: charDelayMs,
      interLineDelayMs: lineDelayMs,
      lineEnding: match.lineEnding,
      hexEscapeEnabled: match.hexEscape,
    );

    final transport = _transportFactory(spec);
    try {
      final data = await _executePacedExchange(
        transport: transport,
        spec: spec,
        singleCommand: match.command,
        scriptText: null,
        pacingConfig: pacing,
        expectPattern: expectPattern,
        readTimeout: Duration(seconds: readTimeoutSec),
      );
      data['macro'] = match.toJson();

      if (expectPattern != null &&
          expectPattern.isNotEmpty &&
          data['matchedExpect'] == false) {
        return emitFailure(
          exitCode: SuiteExitCode.timeout,
          code: 'EXPECT_TIMEOUT',
          message:
              'Timed out after ${readTimeoutSec}s waiting for --expect "$expectPattern".',
          data: data,
        );
      }

      return emitSuccess(data);
    } catch (e) {
      if (e is SuiteCliException) rethrow;
      return emitFailure(
        exitCode: SuiteExitCode.runtimeError,
        code: 'MACRO_RUN_FAILED',
        message: redactSecret(e.toString(), spec.password),
      );
    }
  }
}

// =============================================================================
// gui status | results | shutdown
// =============================================================================

class _GuiCommand extends SuiteCliCommand {
  _GuiCommand() {
    addSubcommand(
      _GuiActionSubcommand('status', 'Query GET /status on running instance.'),
    );
    addSubcommand(
      _GuiActionSubcommand('results', 'Query GET /results on running instance.'),
    );
    addSubcommand(
      _GuiActionSubcommand('shutdown', 'Send POST /shutdown to running instance.'),
    );
  }

  @override
  String get name => 'gui';

  @override
  String get description =>
      'Inspect or shut down a running Console Scout GUI instance.';
}

class _GuiActionSubcommand extends SuiteCliCommand {
  _GuiActionSubcommand(this.name, this.description);

  @override
  final String name;

  @override
  final String description;

  @override
  String get executionMode => 'connect';

  @override
  Future<int> run() async {
    final client = SuiteControlClient.resolve(
      appIdOrAlias: 'console-scout',
      hostOverride: suiteRunner.controlHost,
      portOverride: suiteRunner.controlPortOption,
      tokenOverride: suiteRunner.controlToken,
      timeout: suiteRunner.timeoutDuration ?? const Duration(seconds: 5),
    );

    final SuiteCliEnvelope response;
    switch (name) {
      case 'status':
        response = await client.getStatus();
      case 'results':
        response = await client.getResults();
      case 'shutdown':
        response = await client.shutdown();
      default:
        return emitFailure(
          exitCode: SuiteExitCode.usageError,
          code: 'UNKNOWN_SUBCOMMAND',
          message: 'Unknown gui subcommand: $name',
        );
    }

    if (!response.ok) {
      return emitFailure(
        exitCode: SuiteExitCode.runtimeError,
        code: response.error?.code ?? 'CONTROL_ERROR',
        message: response.error?.message ?? 'Control server returned error.',
        data: response.data,
      );
    }

    return emitSuccess(response.data);
  }
}
