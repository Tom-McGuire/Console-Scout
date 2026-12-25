import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:console_scout/data/services/transports/console_transport.dart';

enum _CliMode {
  userExec,
  privilegedExec,
  globalConfig,
}

/// Interactive simulated Cisco Catalyst switch + RS-232 Projector responder.
class DemoConsoleTransport implements ConsoleTransport {
  final StreamController<Uint8List> _rxController =
      StreamController<Uint8List>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();

  final List<int> _lineBuffer = [];
  bool _inStxFrame = false;
  final List<int> _stxBuffer = [];

  _CliMode _mode = _CliMode.userExec;
  bool _isConnected = false;
  bool _disposed = false;
  bool _projectorPowerOn = true;

  List<String>? _pendingConfigPages;
  int _configPageIndex = 0;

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
  String get displayEndpoint => 'Demo Switch + Projector (9600 8N1)';

  String get _prompt => switch (_mode) {
        _CliMode.userExec => 'CoreSwitch-01>',
        _CliMode.privilegedExec => 'CoreSwitch-01#',
        _CliMode.globalConfig => 'CoreSwitch-01(config)#',
      };

  @override
  Future<void> connect() async {
    if (_disposed) {
      throw StateError('DemoConsoleTransport has been disposed');
    }
    if (_isConnected) {
      return;
    }

    _isConnected = true;
    _mode = _CliMode.userExec;
    _lineBuffer.clear();
    _stxBuffer.clear();
    _inStxFrame = false;
    _pendingConfigPages = null;
    _configPageIndex = 0;

    // Emit realistic ANSI-colored Cisco boot/login banner after brief delay.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!_isConnected || _disposed) {
      return;
    }

    const banner = '\x1B[36m'
        'Cisco IOS Software, C2960X Software (C2960X-UNIVERSALK9-M), Version 15.2(7)E6\r\n'
        'Technical Support: http://www.cisco.com/techsupport\r\n'
        '\x1B[0m'
        '\r\n'
        '\x1B[33mUser Access Verification\x1B[0m\r\n'
        'Console Scout Demo Sandbox ready. Type \x1B[32mhelp\x1B[0m or \x1B[32m?\x1B[0m for commands.\r\n'
        '\r\n'
        'CoreSwitch-01>';
    _emitText(banner);
  }

  @override
  Future<void> disconnect() async {
    _isConnected = false;
    _pendingConfigPages = null;
    _lineBuffer.clear();
    _stxBuffer.clear();
    _inStxFrame = false;
  }

  @override
  Future<void> writeBytes(Uint8List bytes) async {
    if (!_isConnected) {
      throw StateError('DemoConsoleTransport is not connected');
    }

    for (final byte in bytes) {
      // Handle --More-- pagination state first.
      if (_pendingConfigPages != null) {
        if (byte == 0x20) {
          _emitNextConfigPage();
          continue;
        }
        if (byte == 0x03 || byte == 0x71 || byte == 0x51) {
          // Ctrl+C or 'q'/'Q' aborts --More--
          _pendingConfigPages = null;
          _emitText('\r\n$_prompt');
          continue;
        }
        // Ignore other keys during --More-- pause.
        continue;
      }

      // Binary STX..ETX projector frame handling.
      if (byte == 0x02) {
        _inStxFrame = true;
        _stxBuffer.clear();
        continue;
      }

      if (_inStxFrame) {
        if (byte == 0x03) {
          _inStxFrame = false;
          final cmd = ascii.decode(_stxBuffer, allowInvalid: true);
          _stxBuffer.clear();
          _handleProjectorCommand(cmd);
        } else {
          _stxBuffer.add(byte);
        }
        continue;
      }

      // Ctrl+C outside STX frame.
      if (byte == 0x03) {
        _lineBuffer.clear();
        _emitText('^C\r\n$_prompt');
        continue;
      }

      // Backspace / DEL.
      if (byte == 0x08 || byte == 0x7F) {
        if (_lineBuffer.isNotEmpty) {
          _lineBuffer.removeLast();
          _emitText('\x08 \x08');
        }
        continue;
      }

      // Enter (\r or \n).
      if (byte == 0x0D || byte == 0x0A) {
        final command = utf8.decode(_lineBuffer, allowMalformed: true).trim();
        _lineBuffer.clear();
        _emitText('\r\n');
        _handleCliCommand(command);
        continue;
      }

      // Printable ASCII echo.
      if (byte >= 0x20 && byte <= 0x7E) {
        _lineBuffer.add(byte);
        _emitBytes(Uint8List.fromList([byte]));
      }
    }
  }

  void _handleProjectorCommand(String cmd) {
    switch (cmd) {
      case 'PON':
        _projectorPowerOn = true;
        _emitBytes(Uint8List.fromList([0x02, ...ascii.encode('00PON'), 0x03]));
      case 'POF':
        _projectorPowerOn = false;
        _emitBytes(Uint8List.fromList([0x02, ...ascii.encode('00POF'), 0x03]));
      case 'QPW':
        final state = _projectorPowerOn ? '001' : '000';
        _emitBytes(Uint8List.fromList([0x02, ...ascii.encode(state), 0x03]));
      default:
        _emitBytes(Uint8List.fromList([0x02, ...ascii.encode('ERR'), 0x03]));
    }
  }

  void _handleCliCommand(String raw) {
    if (raw.isEmpty) {
      _emitText(_prompt);
      return;
    }

    final lower = raw.toLowerCase();
    switch (lower) {
      case 'help':
      case '?':
        _emitText(
          '\x1B[36mAvailable Demo Commands:\x1B[0m\r\n'
          '  enable                Enter privileged EXEC mode\r\n'
          '  conf t                Enter global configuration mode\r\n'
          '  exit                  Exit current mode\r\n'
          '  show version          Display IOS software & hardware info\r\n'
          '  show interfaces status  Display switch port status table\r\n'
          '  show vlan             Display VLAN database\r\n'
          '  show running-config   Display paged configuration (--More--)\r\n'
          '  \\x02PON\\x03 / \\x02POF\\x03 / \\x02QPW\\x03  RS-232 Projector frames\r\n'
          '$_prompt',
        );

      case 'enable':
        if (_mode == _CliMode.userExec) {
          _mode = _CliMode.privilegedExec;
        }
        _emitText(_prompt);

      case 'conf t':
      case 'configure terminal':
        if (_mode == _CliMode.privilegedExec) {
          _mode = _CliMode.globalConfig;
          _emitText(
            'Enter configuration commands, one per line.  End with CNTL/Z.\r\n'
            '$_prompt',
          );
        } else if (_mode == _CliMode.userExec) {
          _emitText('% Invalid input detected. Type "enable" first.\r\n$_prompt');
        } else {
          _emitText(_prompt);
        }

      case 'exit':
        if (_mode == _CliMode.globalConfig) {
          _mode = _CliMode.privilegedExec;
        } else if (_mode == _CliMode.privilegedExec) {
          _mode = _CliMode.userExec;
        }
        _emitText(_prompt);

      case 'show version':
        _emitText(
          '\x1B[32mCisco IOS Software, C2960X Software (C2960X-UNIVERSALK9-M), Version 15.2(7)E6\x1B[0m\r\n'
          'ROM: Bootstrap program is C2960X boot loader\r\n'
          'CoreSwitch-01 uptime is 42 days, 7 hours, 18 minutes\r\n'
          'System image file is "flash:/c2960x-universalk9-mz.152-7.E6.bin"\r\n'
          '\x1B[36mcisco WS-C2960X-24PS-L\x1B[0m (APM86XXX) processor with 524288K bytes of memory.\r\n'
          '24 Gigabit Ethernet interfaces\r\n'
          '4 Ten Gigabit Ethernet interfaces\r\n'
          '$_prompt',
        );

      case 'show interfaces status':
        _emitText(
          'Port      Name               Status       Vlan       Duplex  Speed Type\r\n'
          'Gi1/0/1   AV-Rack-Uplink     \x1B[32mconnected\x1B[0m    10         a-full  a-1000 10/100/1000BaseTX\r\n'
          'Gi1/0/2   Projector-Ctrl     \x1B[32mconnected\x1B[0m    20         a-full  a-100  10/100/1000BaseTX\r\n'
          'Gi1/0/3   DSP-Matrix         \x1B[32mconnected\x1B[0m    20         a-full  a-1000 10/100/1000BaseTX\r\n'
          'Gi1/0/4   Spare-Bench        \x1B[31mnotconnect\x1B[0m   1          auto    auto   10/100/1000BaseTX\r\n'
          'Te1/0/1   Core-Trunk-01      \x1B[32mconnected\x1B[0m    trunk      full    10G    SFP-10GBase-SR\r\n'
          '$_prompt',
        );

      case 'show vlan':
        _emitText(
          'VLAN Name                             Status    Ports\r\n'
          '---- -------------------------------- --------- -------------------------------\r\n'
          '1    default                          active    Gi1/0/4, Gi1/0/5, Gi1/0/6\r\n'
          '10   AV_MGMT                          active    Gi1/0/1\r\n'
          '20   AV_CONTROL                       active    Gi1/0/2, Gi1/0/3\r\n'
          '99   NATIVE_UNUSED                    active\r\n'
          '$_prompt',
        );

      case 'show running-config':
        _pendingConfigPages = const [
          'Building configuration...\r\n\r\n'
              'Current configuration : 1482 bytes\r\n'
              '!\r\n'
              'version 15.2\r\n'
              'hostname CoreSwitch-01\r\n'
              '!\r\n'
              'vlan 10\r\n'
              ' name AV_MGMT\r\n'
              '!\r\n'
              'vlan 20\r\n'
              ' name AV_CONTROL\r\n',
          '!\r\n'
              'interface GigabitEthernet1/0/1\r\n'
              ' description AV-Rack-Uplink\r\n'
              ' switchport access vlan 10\r\n'
              ' switchport mode access\r\n'
              ' spanning-tree portfast\r\n'
              '!\r\n'
              'interface GigabitEthernet1/0/2\r\n'
              ' description Projector-Ctrl\r\n'
              ' switchport access vlan 20\r\n'
              ' switchport mode access\r\n',
          '!\r\n'
              'interface TenGigabitEthernet1/0/1\r\n'
              ' description Core-Trunk-01\r\n'
              ' switchport mode trunk\r\n'
              '!\r\n'
              'line con 0\r\n'
              ' speed 9600\r\n'
              'line vty 0 4\r\n'
              ' transport input ssh\r\n'
              '!\r\n'
              'end\r\n',
        ];
        _configPageIndex = 0;
        _emitNextConfigPage();

      default:
        _emitText('% Unknown command "$raw". Type "help" for demo commands.\r\n$_prompt');
    }
  }

  void _emitNextConfigPage() {
    final pages = _pendingConfigPages;
    if (pages == null) {
      return;
    }
    if (_configPageIndex < pages.length) {
      final page = pages[_configPageIndex];
      _configPageIndex++;
      if (_configPageIndex < pages.length) {
        _emitText('$page\x1B[7m--More--\x1B[0m ');
      } else {
        _pendingConfigPages = null;
        _emitText('$page$_prompt');
      }
    } else {
      _pendingConfigPages = null;
      _emitText(_prompt);
    }
  }

  void _emitText(String text) {
    _emitBytes(Uint8List.fromList(utf8.encode(text)));
  }

  void _emitBytes(Uint8List bytes) {
    if (_isConnected && !_rxController.isClosed) {
      _rxController.add(bytes);
    }
  }

  @override
  Future<void> sendBreak({
    Duration duration = const Duration(milliseconds: 250),
  }) async {
    if (_isConnected) {
      _pendingConfigPages = null;
      _lineBuffer.clear();
      _emitText('\r\n[BREAK]\r\n$_prompt');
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
