import 'dart:ffi';
import 'dart:typed_data';

import 'package:console_scout/domain/models/serial_config.dart';

/// Exception thrown on Windows serial port I/O errors.
class Win32SerialException implements Exception {
  Win32SerialException(this.message, [this.errorCode]);

  final String message;
  final int? errorCode;

  @override
  String toString() =>
      errorCode != null ? 'Win32SerialException($errorCode): $message' : message;
}

/// Win32 `DCB` structure for serial port configuration.
final class Dcb extends Struct {
  @Uint32()
  external int dcbLength;

  @Uint32()
  external int baudRate;

  @Uint32()
  external int flags;

  @Uint16()
  external int wReserved;

  @Uint16()
  external int xonLim;

  @Uint16()
  external int xoffLim;

  @Uint8()
  external int byteSize;

  @Uint8()
  external int parity;

  @Uint8()
  external int stopBits;

  @Int8()
  external int xonChar;

  @Int8()
  external int xoffChar;

  @Int8()
  external int errorChar;

  @Int8()
  external int eofChar;

  @Int8()
  external int evtChar;

  @Uint16()
  external int wReserved1;
}

/// Win32 `COMMTIMEOUTS` structure for non-blocking/timed serial I/O.
final class CommTimeouts extends Struct {
  @Uint32()
  external int readIntervalTimeout;

  @Uint32()
  external int readTotalTimeoutMultiplier;

  @Uint32()
  external int readTotalTimeoutConstant;

  @Uint32()
  external int writeTotalTimeoutMultiplier;

  @Uint32()
  external int writeTotalTimeoutConstant;
}

typedef _CreateFileWNative = IntPtr Function(
  Pointer<Uint16> lpFileName,
  Uint32 dwDesiredAccess,
  Uint32 dwShareMode,
  Pointer<Void> lpSecurityAttributes,
  Uint32 dwCreationDisposition,
  Uint32 dwFlagsAndAttributes,
  IntPtr hTemplateFile,
);
typedef _CreateFileWDart = int Function(
  Pointer<Uint16> lpFileName,
  int dwDesiredAccess,
  int dwShareMode,
  Pointer<Void> lpSecurityAttributes,
  int dwCreationDisposition,
  int dwFlagsAndAttributes,
  int hTemplateFile,
);

typedef _CloseHandleNative = Int32 Function(IntPtr hObject);
typedef _CloseHandleDart = int Function(int hObject);

typedef _GetCommStateNative = Int32 Function(IntPtr hFile, Pointer<Dcb> lpDcb);
typedef _GetCommStateDart = int Function(int hFile, Pointer<Dcb> lpDcb);

typedef _SetCommStateNative = Int32 Function(IntPtr hFile, Pointer<Dcb> lpDcb);
typedef _SetCommStateDart = int Function(int hFile, Pointer<Dcb> lpDcb);

typedef _SetCommTimeoutsNative =
    Int32 Function(IntPtr hFile, Pointer<CommTimeouts> lpCommTimeouts);
typedef _SetCommTimeoutsDart =
    int Function(int hFile, Pointer<CommTimeouts> lpCommTimeouts);

typedef _WriteFileNative = Int32 Function(
  IntPtr hFile,
  Pointer<Uint8> lpBuffer,
  Uint32 nNumberOfBytesToWrite,
  Pointer<Uint32> lpNumberOfBytesWritten,
  Pointer<Void> lpOverlapped,
);
typedef _WriteFileDart = int Function(
  int hFile,
  Pointer<Uint8> lpBuffer,
  int nNumberOfBytesToWrite,
  Pointer<Uint32> lpNumberOfBytesWritten,
  Pointer<Void> lpOverlapped,
);

typedef _ReadFileNative = Int32 Function(
  IntPtr hFile,
  Pointer<Uint8> lpBuffer,
  Uint32 nNumberOfBytesToRead,
  Pointer<Uint32> lpNumberOfBytesRead,
  Pointer<Void> lpOverlapped,
);
typedef _ReadFileDart = int Function(
  int hFile,
  Pointer<Uint8> lpBuffer,
  int nNumberOfBytesToRead,
  Pointer<Uint32> lpNumberOfBytesRead,
  Pointer<Void> lpOverlapped,
);

typedef _CommBreakNative = Int32 Function(IntPtr hFile);
typedef _CommBreakDart = int Function(int hFile);

typedef _GetLastErrorNative = Uint32 Function();
typedef _GetLastErrorDart = int Function();

typedef _GetProcessHeapNative = IntPtr Function();
typedef _GetProcessHeapDart = int Function();

typedef _HeapAllocNative =
    Pointer<Void> Function(IntPtr hHeap, Uint32 dwFlags, IntPtr dwBytes);
typedef _HeapAllocDart =
    Pointer<Void> Function(int hHeap, int dwFlags, int dwBytes);

typedef _HeapFreeNative =
    Int32 Function(IntPtr hHeap, Uint32 dwFlags, Pointer<Void> lpMem);
typedef _HeapFreeDart =
    int Function(int hHeap, int dwFlags, Pointer<Void> lpMem);

/// Pure `dart:ffi` binding to `kernel32.dll` for Windows COM ports.
class Win32SerialFfi {
  Win32SerialFfi() : _kernel32 = DynamicLibrary.open('kernel32.dll') {
    _createFileW =
        _kernel32.lookupFunction<_CreateFileWNative, _CreateFileWDart>(
          'CreateFileW',
        );
    _closeHandle =
        _kernel32.lookupFunction<_CloseHandleNative, _CloseHandleDart>(
          'CloseHandle',
        );
    _getCommState =
        _kernel32.lookupFunction<_GetCommStateNative, _GetCommStateDart>(
          'GetCommState',
        );
    _setCommState =
        _kernel32.lookupFunction<_SetCommStateNative, _SetCommStateDart>(
          'SetCommState',
        );
    _setCommTimeouts = _kernel32
        .lookupFunction<_SetCommTimeoutsNative, _SetCommTimeoutsDart>(
          'SetCommTimeouts',
        );
    _writeFile = _kernel32.lookupFunction<_WriteFileNative, _WriteFileDart>(
      'WriteFile',
    );
    _readFile = _kernel32.lookupFunction<_ReadFileNative, _ReadFileDart>(
      'ReadFile',
    );
    _setCommBreak =
        _kernel32.lookupFunction<_CommBreakNative, _CommBreakDart>(
          'SetCommBreak',
        );
    _clearCommBreak =
        _kernel32.lookupFunction<_CommBreakNative, _CommBreakDart>(
          'ClearCommBreak',
        );
    _getLastError =
        _kernel32.lookupFunction<_GetLastErrorNative, _GetLastErrorDart>(
          'GetLastError',
        );
    _getProcessHeap =
        _kernel32.lookupFunction<_GetProcessHeapNative, _GetProcessHeapDart>(
          'GetProcessHeap',
        );
    _heapAlloc = _kernel32.lookupFunction<_HeapAllocNative, _HeapAllocDart>(
      'HeapAlloc',
    );
    _heapFree = _kernel32.lookupFunction<_HeapFreeNative, _HeapFreeDart>(
      'HeapFree',
    );
    _heap = _getProcessHeap();
  }

  final DynamicLibrary _kernel32;
  late final _CreateFileWDart _createFileW;
  late final _CloseHandleDart _closeHandle;
  late final _GetCommStateDart _getCommState;
  late final _SetCommStateDart _setCommState;
  late final _SetCommTimeoutsDart _setCommTimeouts;
  late final _WriteFileDart _writeFile;
  late final _ReadFileDart _readFile;
  late final _CommBreakDart _setCommBreak;
  late final _CommBreakDart _clearCommBreak;
  late final _GetLastErrorDart _getLastError;
  late final _GetProcessHeapDart _getProcessHeap;
  late final _HeapAllocDart _heapAlloc;
  late final _HeapFreeDart _heapFree;
  late final int _heap;

  int? _handle;
  Pointer<Uint8>? _readBuf;
  Pointer<Uint32>? _bytesReadPtr;

  static const int _invalidHandleValue = -1;
  static const int _genericRead = 0x80000000;
  static const int _genericWrite = 0x40000000;
  static const int _openExisting = 3;
  static const int _heapZeroMemory = 0x00000008;
  static const int _maxDword = 0xFFFFFFFF;
  static const int _readBufSize = 4096;

  bool get isOpen => _handle != null;

  /// Opens and configures the Windows COM port [portName] (e.g. `COM3`).
  void openPort(String portName, SerialConfig config) {
    if (_handle != null) {
      closePort();
    }

    final devicePath =
        portName.startsWith(r'\\.\') ? portName : r'\\.\' + portName;
    final pathPtr = _allocUtf16(devicePath);
    int handle = _invalidHandleValue;
    try {
      handle = _createFileW(
        pathPtr,
        _genericRead | _genericWrite,
        0,
        nullptr,
        _openExisting,
        0,
        0,
      );
    } finally {
      _freeMem(pathPtr.cast());
    }

    if (handle == _invalidHandleValue || handle == 0) {
      final err = _getLastError();
      throw Win32SerialException('Failed to open $portName (error $err)', err);
    }

    try {
      _configureDcb(handle, config);
      _configureTimeouts(handle);
    } catch (_) {
      _closeHandle(handle);
      rethrow;
    }

    _handle = handle;
    _readBuf = _allocMem(_readBufSize).cast();
    _bytesReadPtr = _allocMem(sizeOf<Uint32>()).cast();
  }

  void _configureDcb(int handle, SerialConfig config) {
    final dcbPtr = _allocMem(sizeOf<Dcb>()).cast<Dcb>();
    try {
      final dcb = dcbPtr.ref;
      dcb.dcbLength = sizeOf<Dcb>();

      if (_getCommState(handle, dcbPtr) == 0) {
        final err = _getLastError();
        throw Win32SerialException('GetCommState failed (error $err)', err);
      }

      dcb.baudRate = config.baudRate;
      dcb.byteSize = config.dataBits;
      dcb.parity = switch (config.parity) {
        SerialParity.none => 0, // NOPARITY
        SerialParity.odd => 1, // ODDPARITY
        SerialParity.even => 2, // EVENPARITY
      };
      dcb.stopBits = config.stopBits == 2 ? 2 : 0; // TWOSTOPBITS : ONESTOPBIT

      // Configure DCB bitfield flags:
      // bit 0: fBinary = 1
      // bit 1: fParity = parity != none
      // bit 2: fOutxCtsFlow
      // bits 4-5: fDtrControl = DTR_CONTROL_ENABLE (1)
      // bit 8: fOutX
      // bit 9: fInX
      // bits 12-13: fRtsControl = RTS_CONTROL_HANDSHAKE (2) or ENABLE (1)
      var flags = 0x0001; // fBinary
      if (config.parity != SerialParity.none) {
        flags |= 0x0002; // fParity
      }
      flags |= 1 << 4; // fDtrControl = DTR_CONTROL_ENABLE

      switch (config.flowControl) {
        case SerialFlowControl.none:
          flags |= 1 << 12; // fRtsControl = RTS_CONTROL_ENABLE
        case SerialFlowControl.rtsCts:
          flags |= 0x0004; // fOutxCtsFlow
          flags |= 2 << 12; // fRtsControl = RTS_CONTROL_HANDSHAKE
        case SerialFlowControl.xonXoff:
          flags |= 0x0100 | 0x0200; // fOutX | fInX
          flags |= 1 << 12; // fRtsControl = RTS_CONTROL_ENABLE
      }
      dcb.flags = flags;

      if (_setCommState(handle, dcbPtr) == 0) {
        final err = _getLastError();
        throw Win32SerialException('SetCommState failed (error $err)', err);
      }
    } finally {
      _freeMem(dcbPtr.cast());
    }
  }

  void _configureTimeouts(int handle) {
    final timeoutsPtr = _allocMem(sizeOf<CommTimeouts>()).cast<CommTimeouts>();
    try {
      // Non-blocking read: return immediately with whatever is in the buffer.
      timeoutsPtr.ref
        ..readIntervalTimeout = _maxDword
        ..readTotalTimeoutMultiplier = 0
        ..readTotalTimeoutConstant = 0
        ..writeTotalTimeoutMultiplier = 0
        ..writeTotalTimeoutConstant = 500;

      if (_setCommTimeouts(handle, timeoutsPtr) == 0) {
        final err = _getLastError();
        throw Win32SerialException('SetCommTimeouts failed (error $err)', err);
      }
    } finally {
      _freeMem(timeoutsPtr.cast());
    }
  }

  /// Writes all [bytes] to the open COM port.
  void writeBytes(Uint8List bytes) {
    final handle = _handle;
    if (handle == null) {
      throw Win32SerialException('Serial port is not open');
    }
    if (bytes.isEmpty) {
      return;
    }

    final buf = _allocMem(bytes.length).cast<Uint8>();
    final writtenPtr = _allocMem(sizeOf<Uint32>()).cast<Uint32>();
    try {
      buf.asTypedList(bytes.length).setAll(0, bytes);
      if (_writeFile(handle, buf, bytes.length, writtenPtr, nullptr) == 0) {
        final err = _getLastError();
        throw Win32SerialException('WriteFile failed (error $err)', err);
      }
    } finally {
      _freeMem(buf.cast());
      _freeMem(writtenPtr.cast());
    }
  }

  /// Reads currently available bytes without blocking. Returns empty if none.
  Uint8List readAvailable() {
    final handle = _handle;
    final buf = _readBuf;
    final bytesReadPtr = _bytesReadPtr;
    if (handle == null || buf == null || bytesReadPtr == null) {
      return Uint8List(0);
    }

    bytesReadPtr.value = 0;
    if (_readFile(handle, buf, _readBufSize, bytesReadPtr, nullptr) == 0) {
      final err = _getLastError();
      throw Win32SerialException('ReadFile failed (error $err)', err);
    }

    final count = bytesReadPtr.value;
    if (count == 0) {
      return Uint8List(0);
    }
    return Uint8List.fromList(buf.asTypedList(count));
  }

  /// Sends a serial BREAK signal for [duration].
  Future<void> sendBreak(Duration duration) async {
    final handle = _handle;
    if (handle == null) {
      throw Win32SerialException('Serial port is not open');
    }
    if (_setCommBreak(handle) == 0) {
      final err = _getLastError();
      throw Win32SerialException('SetCommBreak failed (error $err)', err);
    }
    try {
      await Future<void>.delayed(duration);
    } finally {
      _clearCommBreak(handle);
    }
  }

  /// Closes the COM port handle and frees native buffers.
  void closePort() {
    final handle = _handle;
    _handle = null;
    if (handle != null) {
      _closeHandle(handle);
    }
    final buf = _readBuf;
    _readBuf = null;
    if (buf != null) {
      _freeMem(buf.cast());
    }
    final ptr = _bytesReadPtr;
    _bytesReadPtr = null;
    if (ptr != null) {
      _freeMem(ptr.cast());
    }
  }

  Pointer<Void> _allocMem(int size) {
    final ptr = _heapAlloc(_heap, _heapZeroMemory, size);
    if (ptr == nullptr) {
      throw Win32SerialException('HeapAlloc failed for $size bytes');
    }
    return ptr;
  }

  void _freeMem(Pointer<Void> ptr) {
    if (ptr != nullptr) {
      _heapFree(_heap, 0, ptr);
    }
  }

  Pointer<Uint16> _allocUtf16(String value) {
    final units = value.codeUnits;
    final ptr = _allocMem((units.length + 1) * sizeOf<Uint16>()).cast<Uint16>();
    final view = ptr.asTypedList(units.length + 1);
    for (var i = 0; i < units.length; i++) {
      view[i] = units[i];
    }
    view[units.length] = 0;
    return ptr;
  }
}
