import 'dart:async';
import 'dart:typed_data';

import '../../domain/models/pacing_config.dart';
import '../../domain/models/pacing_progress.dart';
import 'hex_escape_parser.dart';
import 'osc_codec.dart';
import 'transports/console_transport.dart';

class PacedTransmitterService {
  PacedTransmitterService({
    this.onWriteBytes,
    void Function(Uint8List bytes)? onTxChunk,
    void Function(Uint8List bytes)? onTxBytes,
  }) : _onTxChunk = onTxChunk ?? onTxBytes;

  final Future<void> Function(Uint8List bytes)? onWriteBytes;
  final void Function(Uint8List bytes)? _onTxChunk;

  ConsoleTransport? _transport;
  final StreamController<PacingProgress> _progressController =
      StreamController<PacingProgress>.broadcast();
  PacingProgress _currentProgress = PacingProgress.idle;

  bool _isPaused = false;
  bool _isAborted = false;
  bool _disposed = false;
  Completer<void>? _pauseCompleter;
  Completer<void>? _promptCompleter;
  RegExp? _promptRegex;
  DateTime? _lastAutoPagerAt;

  Stream<PacingProgress> get progressStream => _progressController.stream;
  PacingProgress get currentProgress => _currentProgress;

  void attachTransport(ConsoleTransport? transport) {
    _transport = transport;
  }

  void pause() {
    if (!_currentProgress.isRunning || _isPaused) return;
    _isPaused = true;
    _pauseCompleter ??= Completer<void>();
    _emitProgress(
      PacingProgress(
        isRunning: true,
        isPaused: true,
        currentLine: _currentProgress.currentLine,
        totalLines: _currentProgress.totalLines,
        currentByte: _currentProgress.currentByte,
        totalBytes: _currentProgress.totalBytes,
      ),
    );
  }

  void resume() {
    if (!_isPaused) return;
    _isPaused = false;
    final completer = _pauseCompleter;
    _pauseCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
    if (_currentProgress.isRunning) {
      _emitProgress(
        PacingProgress(
          isRunning: true,
          isPaused: false,
          currentLine: _currentProgress.currentLine,
          totalLines: _currentProgress.totalLines,
          currentByte: _currentProgress.currentByte,
          totalBytes: _currentProgress.totalBytes,
        ),
      );
    }
  }

  void abort() {
    _isAborted = true;
    _isPaused = false;
    final pauseCompleter = _pauseCompleter;
    _pauseCompleter = null;
    if (pauseCompleter != null && !pauseCompleter.isCompleted) {
      pauseCompleter.complete();
    }
    final promptCompleter = _promptCompleter;
    _promptCompleter = null;
    _promptRegex = null;
    if (promptCompleter != null && !promptCompleter.isCompleted) {
      promptCompleter.complete();
    }
  }

  Future<void> sendCommand(String command, PacingConfig config) async {
    if (_disposed) return;
    _isAborted = false;
    _isPaused = false;

    final Uint8List allBytes;
    if (_transport?.isOsc == true && !config.hexEscapeEnabled) {
      allBytes = OscCodec.encodeLine(command);
    } else {
      final payload = HexEscapeParser.parse(
        command,
        hexEscapeEnabled: config.hexEscapeEnabled,
      );
      final ending = config.lineEnding.bytes;
      allBytes = Uint8List(payload.length + ending.length)
        ..setRange(0, payload.length, payload)
        ..setRange(payload.length, payload.length + ending.length, ending);
    }

    _emitProgress(
      PacingProgress(
        isRunning: true,
        isPaused: false,
        currentLine: 1,
        totalLines: 1,
        currentByte: 0,
        totalBytes: allBytes.length,
      ),
    );

    try {
      await _sendPacedBytes(
        allBytes,
        interCharDelayMs: config.interCharDelayMs,
        currentLine: 1,
        totalLines: 1,
      );
    } finally {
      _emitProgress(PacingProgress.idle);
    }
  }

  Future<void> sendMultiLine(String script, PacingConfig config) async {
    if (_disposed) return;
    _isAborted = false;
    _isPaused = false;

    final lines = script.split(RegExp(r'\r\n|\r|\n'));
    if (lines.isEmpty) return;

    final totalLines = lines.length;
    _emitProgress(
      PacingProgress(
        isRunning: true,
        isPaused: false,
        currentLine: 0,
        totalLines: totalLines,
        currentByte: 0,
        totalBytes: 0,
      ),
    );

    try {
      for (var lineIndex = 0; lineIndex < totalLines; lineIndex++) {
        if (_isAborted || _disposed) break;
        await _waitIfPaused();
        if (_isAborted || _disposed) break;

        final Uint8List lineBytes;
        if (_transport?.isOsc == true && !config.hexEscapeEnabled) {
          lineBytes = OscCodec.encodeLine(lines[lineIndex]);
        } else {
          final payload = HexEscapeParser.parse(
            lines[lineIndex],
            hexEscapeEnabled: config.hexEscapeEnabled,
          );
          final ending = config.lineEnding.bytes;
          lineBytes = Uint8List(payload.length + ending.length)
            ..setRange(0, payload.length, payload)
            ..setRange(payload.length, payload.length + ending.length, ending);
        }

        await _sendPacedBytes(
          lineBytes,
          interCharDelayMs: config.interCharDelayMs,
          currentLine: lineIndex + 1,
          totalLines: totalLines,
        );

        if (_isAborted || _disposed) break;

        if (lineIndex < totalLines - 1) {
          if (config.waitForPrompt) {
            await _waitForPromptOrTimeout(config.promptPattern);
          } else if (config.interLineDelayMs > 0) {
            await Future<void>.delayed(
              Duration(milliseconds: config.interLineDelayMs),
            );
          } else {
            await Future<void>.delayed(Duration.zero);
          }
        }
      }
    } finally {
      _promptCompleter = null;
      _promptRegex = null;
      _emitProgress(PacingProgress.idle);
    }
  }

  Future<void> sendRawByte(int byte) async {
    await sendRawBytes(Uint8List.fromList([byte & 0xFF]));
  }

  Future<void> sendRawBytes(Uint8List bytes) async {
    if (_disposed || bytes.isEmpty) return;
    await _writeBytes(bytes);
    _onTxChunk?.call(bytes);
  }

  void notifyRxText(String rxText, PacingConfig config) {
    if (_disposed || rxText.isEmpty) return;

    final promptCompleter = _promptCompleter;
    final promptRegex = _promptRegex;
    if (promptCompleter != null &&
        !promptCompleter.isCompleted &&
        promptRegex != null &&
        promptRegex.hasMatch(rxText)) {
      _promptCompleter = null;
      _promptRegex = null;
      promptCompleter.complete();
    }

    if (config.autoPagerEnabled && rxText.toLowerCase().contains('--more--')) {
      final now = DateTime.now();
      final last = _lastAutoPagerAt;
      if (last == null ||
          now.difference(last) >= const Duration(milliseconds: 250)) {
        _lastAutoPagerAt = now;
        unawaited(sendRawByte(0x20));
      }
    }
  }

  void dispose() {
    _disposed = true;
    abort();
    _progressController.close();
  }

  Future<void> _sendPacedBytes(
    Uint8List bytes, {
    required int interCharDelayMs,
    required int currentLine,
    required int totalLines,
  }) async {
    if (bytes.isEmpty) return;

    if (_transport?.isDatagram == true) {
      if (_isAborted || _disposed) return;
      await _waitIfPaused();
      if (_isAborted || _disposed) return;

      await _writeBytes(bytes);
      _onTxChunk?.call(bytes);
      _emitProgress(
        PacingProgress(
          isRunning: true,
          isPaused: _isPaused,
          currentLine: currentLine,
          totalLines: totalLines,
          currentByte: bytes.length,
          totalBytes: bytes.length,
        ),
      );
      return;
    }

    for (var i = 0; i < bytes.length; i++) {
      if (_isAborted || _disposed) break;
      await _waitIfPaused();
      if (_isAborted || _disposed) break;

      final singleByte = Uint8List.fromList([bytes[i]]);
      await _writeBytes(singleByte);
      _onTxChunk?.call(singleByte);

      _emitProgress(
        PacingProgress(
          isRunning: true,
          isPaused: _isPaused,
          currentLine: currentLine,
          totalLines: totalLines,
          currentByte: i + 1,
          totalBytes: bytes.length,
        ),
      );

      if (i < bytes.length - 1) {
        if (interCharDelayMs > 0) {
          await Future<void>.delayed(Duration(milliseconds: interCharDelayMs));
        } else {
          await Future<void>.delayed(Duration.zero);
        }
      }
    }
  }

  Future<void> _waitIfPaused() async {
    while (_isPaused && !_isAborted && !_disposed) {
      final completer = _pauseCompleter ??= Completer<void>();
      await completer.future;
    }
  }

  Future<void> _waitForPromptOrTimeout(String pattern) async {
    RegExp? regex;
    try {
      regex = RegExp(pattern, multiLine: true);
    } catch (_) {
      regex = null;
    }
    if (regex == null) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      return;
    }

    final completer = Completer<void>();
    _promptCompleter = completer;
    _promptRegex = regex;

    try {
      await completer.future.timeout(const Duration(seconds: 5));
    } on TimeoutException {
      // Safety timeout reached; continue script execution.
    } finally {
      if (identical(_promptCompleter, completer)) {
        _promptCompleter = null;
        _promptRegex = null;
      }
    }
  }

  Future<void> _writeBytes(Uint8List bytes) async {
    final writeCallback = onWriteBytes;
    if (writeCallback != null) {
      await writeCallback(bytes);
      return;
    }
    final transport = _transport;
    if (transport != null && transport.isConnected) {
      await transport.writeBytes(bytes);
    }
  }

  void _emitProgress(PacingProgress progress) {
    _currentProgress = progress;
    if (!_disposed && !_progressController.isClosed) {
      _progressController.add(progress);
    }
  }
}
