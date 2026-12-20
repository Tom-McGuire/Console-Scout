import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:console_scout/domain/models/serial_config.dart';

/// Exception thrown when opening a POSIX serial port fails due to permissions.
class SerialPermissionException implements Exception {
  SerialPermissionException(this.portPath, this.message);

  final String portPath;
  final String message;

  @override
  String toString() => 'SerialPermissionException($portPath): $message';
}

/// Exception thrown on general POSIX serial port I/O errors.
class PosixSerialException implements Exception {
  PosixSerialException(this.message, [this.errno]);

  final String message;
  final int? errno;

  @override
  String toString() =>
      errno != null ? 'PosixSerialException($errno): $message' : message;
}

typedef _OpenNative = Int32 Function(Pointer<Uint8> pathname, Int32 flags);
typedef _OpenDart = int Function(Pointer<Uint8> pathname, int flags);

typedef _CloseNative = Int32 Function(Int32 fd);
typedef _CloseDart = int Function(int fd);

typedef _ReadNative =
    IntPtr Function(Int32 fd, Pointer<Uint8> buf, IntPtr count);
typedef _ReadDart = int Function(int fd, Pointer<Uint8> buf, int count);

typedef _WriteNative =
    IntPtr Function(Int32 fd, Pointer<Uint8> buf, IntPtr count);
typedef _WriteDart = int Function(int fd, Pointer<Uint8> buf, int count);

typedef _TcGetAttrNative = Int32 Function(Int32 fd, Pointer<Uint8> termios);
typedef _TcGetAttrDart = int Function(int fd, Pointer<Uint8> termios);

typedef _TcSetAttrNative =
    Int32 Function(Int32 fd, Int32 optionalActions, Pointer<Uint8> termios);
typedef _TcSetAttrDart =
    int Function(int fd, int optionalActions, Pointer<Uint8> termios);

typedef _CfMakeRawNative = Void Function(Pointer<Uint8> termios);
typedef _CfMakeRawDart = void Function(Pointer<Uint8> termios);

typedef _CfSetSpeedNative = Int32 Function(Pointer<Uint8> termios, IntPtr speed);
typedef _CfSetSpeedDart = int Function(Pointer<Uint8> termios, int speed);

typedef _TcSendBreakNative = Int32 Function(Int32 fd, Int32 duration);
typedef _TcSendBreakDart = int Function(int fd, int duration);

typedef _ErrnoLocationNative = Pointer<Int32> Function();
typedef _ErrnoLocationDart = Pointer<Int32> Function();

typedef _CallocNative = Pointer<Uint8> Function(IntPtr nmemb, IntPtr size);
typedef _CallocDart = Pointer<Uint8> Function(int nmemb, int size);

typedef _FreeNative = Void Function(Pointer<Uint8> ptr);
typedef _FreeDart = void Function(Pointer<Uint8> ptr);

/// Pure `dart:ffi` binding to `libc` for Linux and macOS serial ports.
class PosixSerialFfi {
  PosixSerialFfi() : _lib = _openLibc() {
    _open = _lib.lookupFunction<_OpenNative, _OpenDart>('open');
    _close = _lib.lookupFunction<_CloseNative, _CloseDart>('close');
    _read = _lib.lookupFunction<_ReadNative, _ReadDart>('read');
    _write = _lib.lookupFunction<_WriteNative, _WriteDart>('write');
    _tcgetattr =
        _lib.lookupFunction<_TcGetAttrNative, _TcGetAttrDart>('tcgetattr');
    _tcsetattr =
        _lib.lookupFunction<_TcSetAttrNative, _TcSetAttrDart>('tcsetattr');
    _cfmakeraw =
        _lib.lookupFunction<_CfMakeRawNative, _CfMakeRawDart>('cfmakeraw');
    _cfsetispeed =
        _lib.lookupFunction<_CfSetSpeedNative, _CfSetSpeedDart>('cfsetispeed');
    _cfsetospeed =
        _lib.lookupFunction<_CfSetSpeedNative, _CfSetSpeedDart>('cfsetospeed');
    _tcsendbreak =
        _lib.lookupFunction<_TcSendBreakNative, _TcSendBreakDart>('tcsendbreak');
    _errnoLocation = _lib.lookupFunction<_ErrnoLocationNative, _ErrnoLocationDart>(
      Platform.isMacOS ? '__error' : '__errno_location',
    );
    _calloc = _lib.lookupFunction<_CallocNative, _CallocDart>('calloc');
    _free = _lib.lookupFunction<_FreeNative, _FreeDart>('free');
  }

  static DynamicLibrary _openLibc() {
    if (Platform.isMacOS) {
      return DynamicLibrary.open('/usr/lib/libSystem.B.dylib');
    }
    try {
      return DynamicLibrary.open('libc.so.6');
    } catch (_) {
      return DynamicLibrary.process();
    }
  }

  final DynamicLibrary _lib;
  late final _OpenDart _open;
  late final _CloseDart _close;
  late final _ReadDart _read;
  late final _WriteDart _write;
  late final _TcGetAttrDart _tcgetattr;
  late final _TcSetAttrDart _tcsetattr;
  late final _CfMakeRawDart _cfmakeraw;
  late final _CfSetSpeedDart _cfsetispeed;
  late final _CfSetSpeedDart _cfsetospeed;
  late final _TcSendBreakDart _tcsendbreak;
  late final _ErrnoLocationDart _errnoLocation;
  late final _CallocDart _calloc;
  late final _FreeDart _free;

  int? _fd;
  Pointer<Uint8>? _readBuf;
  static const int _readBufSize = 4096;
  static const int _termiosBufSize = 128;

  static const int _oRdwr = 0x0002;
  static int get _oNoctty => Platform.isMacOS ? 0x20000 : 0x0100;
  static int get _oNonblock => Platform.isMacOS ? 0x0004 : 0x0800;
  static const int _tcsanow = 0;

  static const int _eacces = 13;
  static int get _eagain => Platform.isMacOS ? 35 : 11;

  bool get isOpen => _fd != null;

  int _lastErrno() => _errnoLocation().value;

  /// Opens and configures the serial port at [path] with [config].
  void openPort(String path, SerialConfig config) {
    if (_fd != null) {
      closePort();
    }

    final pathPtr = _allocCString(path);
    int fd = -1;
    try {
      fd = _open(pathPtr, _oRdwr | _oNoctty | _oNonblock);
    } finally {
      _free(pathPtr);
    }

    if (fd < 0) {
      final err = _lastErrno();
      if (err == _eacces) {
        throw SerialPermissionException(
          path,
          'Permission denied opening $path. On Linux, grant serial access with: '
          'sudo usermod -aG dialout \$USER (then log out and back in).',
        );
      }
      throw PosixSerialException('Failed to open $path (errno $err)', err);
    }

    try {
      _configureTermios(fd, config);
    } catch (e) {
      _close(fd);
      rethrow;
    }

    _fd = fd;
    _readBuf = _calloc(_readBufSize, 1);
  }

  void _configureTermios(int fd, SerialConfig config) {
    final termios = _calloc(_termiosBufSize, 1);
    try {
      if (_tcgetattr(fd, termios) != 0) {
        final err = _lastErrno();
        throw PosixSerialException('tcgetattr failed (errno $err)', err);
      }

      _cfmakeraw(termios);

      final baudConst = _baudRateConstant(config.baudRate);
      if (_cfsetispeed(termios, baudConst) != 0 ||
          _cfsetospeed(termios, baudConst) != 0) {
        final err = _lastErrno();
        throw PosixSerialException(
          'Unsupported baud rate ${config.baudRate} (errno $err)',
          err,
        );
      }

      if (Platform.isMacOS) {
        _applyMacOsFlags(termios, config);
      } else {
        _applyLinuxFlags(termios, config);
      }

      if (_tcsetattr(fd, _tcsanow, termios) != 0) {
        final err = _lastErrno();
        throw PosixSerialException('tcsetattr failed (errno $err)', err);
      }
    } finally {
      _free(termios);
    }
  }

  void _applyLinuxFlags(Pointer<Uint8> termios, SerialConfig config) {
    final u32 = termios.cast<Uint32>();
    var iflag = u32[0];
    var cflag = u32[2];

    // Enable receiver, ignore modem control lines.
    const cread = 0x0080;
    const clocal = 0x0800;
    cflag |= cread | clocal;

    // Data bits.
    const csize = 0x0030;
    const cs7 = 0x0020;
    const cs8 = 0x0030;
    cflag &= ~csize;
    cflag |= config.dataBits == 7 ? cs7 : cs8;

    // Parity.
    const parenb = 0x0100;
    const parodd = 0x0200;
    switch (config.parity) {
      case SerialParity.none:
        cflag &= ~(parenb | parodd);
      case SerialParity.even:
        cflag |= parenb;
        cflag &= ~parodd;
      case SerialParity.odd:
        cflag |= parenb | parodd;
    }

    // Stop bits.
    const cstopb = 0x0040;
    if (config.stopBits == 2) {
      cflag |= cstopb;
    } else {
      cflag &= ~cstopb;
    }

    // Flow control.
    const crtscts = 0x80000000;
    const ixon = 0x0400;
    const ixoff = 0x1000;
    const ixany = 0x0800;
    cflag &= ~crtscts;
    iflag &= ~(ixon | ixoff | ixany);
    switch (config.flowControl) {
      case SerialFlowControl.none:
        break;
      case SerialFlowControl.rtsCts:
        cflag |= crtscts;
      case SerialFlowControl.xonXoff:
        iflag |= ixon | ixoff;
    }

    u32[0] = iflag;
    u32[2] = cflag;
  }

  void _applyMacOsFlags(Pointer<Uint8> termios, SerialConfig config) {
    final u64 = termios.cast<Uint64>();
    var iflag = u64[0];
    var cflag = u64[2];

    const cread = 0x0800;
    const clocal = 0x8000;
    cflag |= cread | clocal;

    const csize = 0x0300;
    const cs7 = 0x0200;
    const cs8 = 0x0300;
    cflag &= ~csize;
    cflag |= config.dataBits == 7 ? cs7 : cs8;

    const parenb = 0x1000;
    const parodd = 0x2000;
    switch (config.parity) {
      case SerialParity.none:
        cflag &= ~(parenb | parodd);
      case SerialParity.even:
        cflag |= parenb;
        cflag &= ~parodd;
      case SerialParity.odd:
        cflag |= parenb | parodd;
    }

    const cstopb = 0x0400;
    if (config.stopBits == 2) {
      cflag |= cstopb;
    } else {
      cflag &= ~cstopb;
    }

    const crtscts = 0x00030000;
    const ixon = 0x0200;
    const ixoff = 0x0400;
    const ixany = 0x0800;
    cflag &= ~crtscts;
    iflag &= ~(ixon | ixoff | ixany);
    switch (config.flowControl) {
      case SerialFlowControl.none:
        break;
      case SerialFlowControl.rtsCts:
        cflag |= crtscts;
      case SerialFlowControl.xonXoff:
        iflag |= ixon | ixoff;
    }

    u64[0] = iflag;
    u64[2] = cflag;
  }

  int _baudRateConstant(int baudRate) {
    if (Platform.isMacOS) {
      return baudRate;
    }
    return switch (baudRate) {
      1200 => 9,
      2400 => 11,
      4800 => 12,
      9600 => 13,
      19200 => 14,
      38400 => 15,
      57600 => 4097,
      115200 => 4098,
      230400 => 4099,
      _ => throw PosixSerialException('Unsupported baud rate: $baudRate'),
    };
  }

  /// Writes all [bytes] to the open serial port.
  void writeBytes(Uint8List bytes) {
    final fd = _fd;
    if (fd == null) {
      throw PosixSerialException('Serial port is not open');
    }
    if (bytes.isEmpty) {
      return;
    }

    final buf = _calloc(bytes.length, 1);
    try {
      buf.asTypedList(bytes.length).setAll(0, bytes);
      var offset = 0;
      while (offset < bytes.length) {
        final written = _write(fd, buf + offset, bytes.length - offset);
        if (written < 0) {
          final err = _lastErrno();
          if (err == _eagain) {
            continue;
          }
          throw PosixSerialException('Serial write failed (errno $err)', err);
        }
        offset += written;
      }
    } finally {
      _free(buf);
    }
  }

  /// Reads currently available bytes without blocking. Returns empty if none.
  Uint8List readAvailable() {
    final fd = _fd;
    final buf = _readBuf;
    if (fd == null || buf == null) {
      return Uint8List(0);
    }

    final bytesRead = _read(fd, buf, _readBufSize);
    if (bytesRead < 0) {
      final err = _lastErrno();
      if (err == _eagain) {
        return Uint8List(0);
      }
      throw PosixSerialException('Serial read failed (errno $err)', err);
    }
    if (bytesRead == 0) {
      return Uint8List(0);
    }
    return Uint8List.fromList(buf.asTypedList(bytesRead));
  }

  /// Sends a serial BREAK signal for [duration].
  void sendBreak(Duration duration) {
    final fd = _fd;
    if (fd == null) {
      throw PosixSerialException('Serial port is not open');
    }
    // tcsendbreak duration=0 transmits a break for 0.25-0.5s on POSIX.
    final result = _tcsendbreak(fd, 0);
    if (result != 0) {
      final err = _lastErrno();
      throw PosixSerialException('tcsendbreak failed (errno $err)', err);
    }
  }

  /// Closes the serial port and releases native buffers.
  void closePort() {
    final fd = _fd;
    _fd = null;
    if (fd != null) {
      _close(fd);
    }
    final buf = _readBuf;
    _readBuf = null;
    if (buf != null) {
      _free(buf);
    }
  }

  Pointer<Uint8> _allocCString(String value) {
    final encoded = utf8.encode(value);
    final ptr = _calloc(encoded.length + 1, 1);
    ptr.asTypedList(encoded.length).setAll(0, encoded);
    ptr[encoded.length] = 0;
    return ptr;
  }
}
