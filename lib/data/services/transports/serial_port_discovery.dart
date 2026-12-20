import 'dart:io';

import 'package:console_scout/domain/models/serial_port_info.dart';

/// Discovers available serial ports across Linux, macOS, and Windows.
class SerialPortDiscovery {
  const SerialPortDiscovery();

  static const Map<String, String> _usbVendorChipsets = {
    '0403': 'FTDI USB-Serial',
    '10c4': 'Silicon Labs CP210x',
    '067b': 'Prolific PL2303',
    '1a86': 'WCH CH340',
  };

  /// Returns a list of discovered serial ports on the current platform.
  ///
  /// Never throws if `/dev` or `reg` is unavailable; returns an empty list
  /// gracefully instead.
  Future<List<SerialPortInfo>> discoverPorts() async {
    try {
      if (Platform.isLinux) {
        return await _discoverLinuxPorts();
      }
      if (Platform.isMacOS) {
        return await _discoverMacOsPorts();
      }
      if (Platform.isWindows) {
        return await _discoverWindowsPorts();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<List<SerialPortInfo>> _discoverLinuxPorts() async {
    final devDir = Directory('/dev');
    if (!await devDir.exists()) {
      return const [];
    }

    final ports = <SerialPortInfo>[];
    await for (final entity in devDir.list(followLinks: false)) {
      final name = entity.path.split('/').last;
      final isUsb = name.startsWith('ttyUSB');
      final isAcm = name.startsWith('ttyACM');
      final isStandardTtyS =
          name == 'ttyS0' ||
          name == 'ttyS1' ||
          name == 'ttyS2' ||
          name == 'ttyS3';

      if (!isUsb && !isAcm && !isStandardTtyS) {
        continue;
      }

      final portPath = '/dev/$name';
      final sysDevice = Directory('/sys/class/tty/$name/device');

      var vendorId = await _readSysAttr(sysDevice.path, 'idVendor');
      var productId = await _readSysAttr(sysDevice.path, 'idProduct');
      var product = await _readSysAttr(sysDevice.path, 'product');
      var manufacturer = await _readSysAttr(sysDevice.path, 'manufacturer');

      vendorId = vendorId.toLowerCase();
      productId = productId.toLowerCase();

      final chipset = _usbVendorChipsets[vendorId] ?? '';
      final descParts = <String>[
        if (manufacturer.isNotEmpty) manufacturer,
        if (product.isNotEmpty) product,
      ];
      final description = descParts.isNotEmpty
          ? descParts.join(' ')
          : (isStandardTtyS ? 'Standard Serial Port' : '');

      ports.add(
        SerialPortInfo(
          portName: portPath,
          description: description,
          chipset: chipset,
          vendorId: vendorId,
          productId: productId,
        ),
      );
    }

    ports.sort((a, b) => a.portName.compareTo(b.portName));
    return ports;
  }

  Future<String> _readSysAttr(String devicePath, String attr) async {
    for (final relative in ['../$attr', '../../$attr']) {
      try {
        final file = File('$devicePath/$relative');
        if (await file.exists()) {
          final value = (await file.readAsString()).trim();
          if (value.isNotEmpty) {
            return value;
          }
        }
      } catch (_) {
        // Ignore unreadable sysfs attributes.
      }
    }
    return '';
  }

  Future<List<SerialPortInfo>> _discoverMacOsPorts() async {
    final devDir = Directory('/dev');
    if (!await devDir.exists()) {
      return const [];
    }

    final ports = <SerialPortInfo>[];
    await for (final entity in devDir.list(followLinks: false)) {
      final name = entity.path.split('/').last;
      if (!name.startsWith('cu.')) {
        continue;
      }

      final chipset = _inferMacOsChipset(name);
      ports.add(
        SerialPortInfo(
          portName: '/dev/$name',
          description: name,
          chipset: chipset,
        ),
      );
    }

    ports.sort((a, b) => a.portName.compareTo(b.portName));
    return ports;
  }

  String _inferMacOsChipset(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('wchusbserial')) {
      return 'WCH CH340';
    }
    if (lower.contains('usbserial')) {
      return 'FTDI / USB-Serial';
    }
    if (lower.contains('slab')) {
      return 'Silicon Labs CP210x';
    }
    if (lower.contains('usbmodem')) {
      return 'USB CDC Modem';
    }
    return '';
  }

  Future<List<SerialPortInfo>> _discoverWindowsPorts() async {
    final result = await Process.run('reg', [
      'query',
      r'HKLM\HARDWARE\DEVICEMAP\SERIALCOMM',
    ]);
    if (result.exitCode != 0) {
      return const [];
    }

    final output = result.stdout?.toString() ?? '';
    final ports = <SerialPortInfo>[];
    final pattern = RegExp(
      r'^\s*(\S+)\s+REG_SZ\s+(COM\d+)\s*$',
      caseSensitive: false,
      multiLine: true,
    );

    for (final match in pattern.allMatches(output)) {
      final driverName = match.group(1) ?? '';
      final comPort = (match.group(2) ?? '').toUpperCase();
      final comNumber = int.tryParse(comPort.replaceFirst('COM', ''));
      if (comNumber == null || comNumber < 1 || comNumber > 256) {
        continue;
      }
      ports.add(
        SerialPortInfo(
          portName: comPort,
          description: driverName,
        ),
      );
    }

    ports.sort((a, b) {
      final aNum = int.tryParse(a.portName.replaceFirst('COM', '')) ?? 0;
      final bNum = int.tryParse(b.portName.replaceFirst('COM', '')) ?? 0;
      return aNum.compareTo(bNum);
    });
    return ports;
  }
}
