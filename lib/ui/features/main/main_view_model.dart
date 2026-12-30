import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:network_suite_shared/network_suite_shared.dart';
import 'package:path/path.dart' as p;

import '../../../data/services/macro_repository.dart';
import '../../../data/services/osc_codec.dart';
import '../../../data/services/paced_transmitter_service.dart';
import '../../../data/services/session_log_service.dart';
import '../../../data/services/transports/console_transport.dart';
import '../../../data/services/transports/demo_console_transport.dart';
import '../../../data/services/transports/osc_transport.dart';
import '../../../data/services/transports/serial_port_discovery.dart';
import '../../../data/services/transports/serial_transport.dart';
import '../../../data/services/transports/ssh_transport.dart';
import '../../../data/services/transports/tcp_transport.dart';
import '../../../data/services/transports/telnet_transport.dart';
import '../../../data/services/transports/udp_transport.dart';
import '../../../domain/models/console_entry.dart';
import '../../../domain/models/console_macro.dart';
import '../../../domain/models/console_transport_type.dart';
import '../../../domain/models/launch_adapter_config.dart';
import '../../../domain/models/network_adapter_option.dart';
import '../../../domain/models/network_target_config.dart';
import '../../../domain/models/pacing_config.dart';
import '../../../domain/models/pacing_progress.dart';
import '../../../domain/models/serial_config.dart';
import '../../../domain/models/serial_port_info.dart';

class MainViewModel extends ChangeNotifier {
  MainViewModel({
    SerialPortDiscovery? portDiscovery,
    MacroRepository? macroRepository,
    SessionLogService? sessionLogService,
    this.initialAdapterConfig,
    Future<List<NetworkAdapterOption>> Function()? adapterDiscovery,
  })  : _portDiscovery = portDiscovery ?? SerialPortDiscovery(),
        _macroRepository = macroRepository ?? MacroRepository(),
        _sessionLogService = sessionLogService ?? SessionLogService(),
        _adapterDiscovery =
            adapterDiscovery ?? NetworkAdapterOption.discoverAdapters {
    _transmitter = PacedTransmitterService(
      onTxBytes: _handleTxBytes,
    );
    _progressSub = _transmitter.progressStream.listen((progress) {
      _pacingProgress = progress;
      notifyListeners();
    });
    _init();
  }

  static const int _maxEntries = 100000;

  final SerialPortDiscovery _portDiscovery;
  final MacroRepository _macroRepository;
  final SessionLogService _sessionLogService;
  final LaunchAdapterConfig? initialAdapterConfig;
  final Future<List<NetworkAdapterOption>> Function() _adapterDiscovery;
  late final PacedTransmitterService _transmitter;

  StreamSubscription<PacingProgress>? _progressSub;
  StreamSubscription<Uint8List>? _rxSub;
  StreamSubscription<String>? _errSub;

  ConsoleTransport? _transport;
  Timer? _rxFlushTimer;
  final List<int> _rxLineBuffer = [];

  ConsoleTransportType _transportType = ConsoleTransportType.serial;
  List<SerialPortInfo> _availablePorts = const [];
  SerialPortInfo? _selectedPort;
  List<NetworkAdapterOption> _availableAdapters = const [];
  NetworkAdapterOption? _selectedAdapter;
  bool _appliedInitialAdapter = false;
  SerialConfig _serialConfig = SerialConfig.preset9600;
  NetworkTargetConfig _networkConfig = const NetworkTargetConfig();
  PacingConfig _pacingConfig = const PacingConfig();
  PacingProgress _pacingProgress = PacingProgress.idle;

  bool _isConnected = false;
  bool _disposed = false;
  bool _isConnecting = false;
  bool _isDemoMode = false;
  bool _isLiveMode = false;
  bool _isHexView = false;
  bool _showTimestamps = true;
  bool _showDirectionTags = true;
  bool _autoScroll = true;
  bool _isMacroSidebarOpen = true;
  String _searchQuery = '';
  String? _lastError;

  int _txBytes = 0;
  int _rxBytes = 0;
  int _nextEntryId = 1;

  final List<ConsoleEntry> _entries = [];
  List<ConsoleMacro> _macros = const [];
  List<String> _customGroups = const [];
  final List<String> _commandHistory = [];
  int _historyCursor = -1;

  // Getters
  ConsoleTransportType get transportType => _transportType;
  List<SerialPortInfo> get availablePorts => _availablePorts;
  SerialPortInfo? get selectedPort => _selectedPort;
  List<NetworkAdapterOption> get availableAdapters => _availableAdapters;
  NetworkAdapterOption? get selectedAdapter => _selectedAdapter;
  SerialConfig get serialConfig => _serialConfig;
  NetworkTargetConfig get networkConfig => _networkConfig;
  PacingConfig get pacingConfig => _pacingConfig;
  PacingProgress get pacingProgress => _pacingProgress;

  bool get isConnected => _isConnected;
  bool get isConnecting => _isConnecting;
  bool get isDemoMode => _isDemoMode;
  bool get isLiveMode => _isLiveMode;
  bool get isHexView => _isHexView;
  bool get showTimestamps => _showTimestamps;
  bool get showDirectionTags => _showDirectionTags;
  bool get autoScroll => _autoScroll;
  bool get isMacroSidebarOpen => _isMacroSidebarOpen;
  bool get isAutoLogEnabled => _sessionLogService.isAutoLogging;
  String get searchQuery => _searchQuery;
  String? get lastError => _lastError;
  int get txBytes => _txBytes;
  int get rxBytes => _rxBytes;
  List<ConsoleMacro> get macros => _macros;

  List<String> get macroGroups {
    final result = <String>[];
    final seen = <String>{};
    for (final macro in _macros) {
      final g = macro.group.trim();
      if (g.isNotEmpty && seen.add(g.toLowerCase())) {
        result.add(g);
      }
    }
    for (final g in _customGroups) {
      final trimmed = g.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed.toLowerCase())) {
        result.add(trimmed);
      }
    }
    return result;
  }

  String get endpointLabel {
    if (_isDemoMode) return 'Demo Switch & AV Console';
    if (_transportType == ConsoleTransportType.serial) {
      final port = _selectedPort?.portName ?? 'No Port';
      return '$port @ ${_serialConfig.shortLabel}';
    }
    final adapter = _selectedAdapter;
    final via = adapter != null ? ' via ${adapter.name}' : '';
    return '${_transportType.label} ${_networkConfig.displayEndpoint}$via';
  }

  List<ConsoleEntry> get filteredEntries {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return List.unmodifiable(_entries);
    return _entries
        .where((e) => e.text.toLowerCase().contains(query))
        .toList(growable: false);
  }

  Future<void> _init() async {
    await refreshPorts();
    await refreshNetworkAdapters();
    await _loadMacros();
    await _loadHistory();
  }

  Future<void> refreshNetworkAdapters() async {
    try {
      final adapters = await _adapterDiscovery();
      _availableAdapters = adapters;
      if (!_appliedInitialAdapter) {
        _appliedInitialAdapter = true;
        final initial = initialAdapterConfig;
        if (initial != null && initial.hasAdapterOverride) {
          _selectedAdapter = initial.matchAdapter(adapters);
        }
      } else if (_selectedAdapter != null &&
          !adapters.contains(_selectedAdapter)) {
        _selectedAdapter = null;
      }
      notifyListeners();
    } catch (_) {
      _availableAdapters = const [];
      notifyListeners();
    }
  }

  void selectNetworkAdapter(NetworkAdapterOption? adapter) {
    if (_isConnected) return;
    _selectedAdapter = adapter;
    notifyListeners();
  }

  Future<void> refreshPorts() async {
    try {
      final ports = await _portDiscovery.discoverPorts();
      _availablePorts = ports;
      if (ports.isNotEmpty) {
        final existing = _selectedPort;
        if (existing == null ||
            !ports.any((p) => p.portName == existing.portName)) {
          _selectedPort = ports.first;
        }
      } else {
        _selectedPort = null;
      }
      notifyListeners();
    } catch (e) {
      _lastError = 'Port discovery failed: $e';
      notifyListeners();
    }
  }

  void setTransportType(ConsoleTransportType type) {
    if (_isConnected || _transportType == type) return;
    _transportType = type;
    const defaultPorts = {22, 23, 4352, 5000, 8000};
    if (type == ConsoleTransportType.tcp &&
        defaultPorts.contains(_networkConfig.port)) {
      _networkConfig = _networkConfig.copyWith(port: 4352);
    } else if (type == ConsoleTransportType.udp &&
        defaultPorts.contains(_networkConfig.port)) {
      _networkConfig = _networkConfig.copyWith(port: 5000);
    } else if (type == ConsoleTransportType.osc &&
        defaultPorts.contains(_networkConfig.port)) {
      _networkConfig = _networkConfig.copyWith(port: 8000);
    } else if (type == ConsoleTransportType.telnet &&
        defaultPorts.contains(_networkConfig.port)) {
      _networkConfig = _networkConfig.copyWith(port: 23);
    } else if (type == ConsoleTransportType.ssh &&
        defaultPorts.contains(_networkConfig.port)) {
      _networkConfig = _networkConfig.copyWith(port: 22);
    }
    notifyListeners();
  }

  void selectPort(SerialPortInfo? port) {
    if (_isConnected) return;
    _selectedPort = port;
    notifyListeners();
  }

  void updateHost(String host) {
    _networkConfig = _networkConfig.copyWith(host: host.trim());
  }

  void updatePortNumber(int port) {
    if (port > 0 && port <= 65535) {
      _networkConfig = _networkConfig.copyWith(port: port);
    }
  }

  void updateConnectionConfigs(
    SerialConfig serial,
    NetworkTargetConfig network,
  ) {
    _serialConfig = serial;
    _networkConfig = network;
    notifyListeners();
  }

  void updatePacingConfig(PacingConfig config) {
    _pacingConfig = config;
    notifyListeners();
  }

  void toggleLiveMode() {
    _isLiveMode = !_isLiveMode;
    notifyListeners();
  }

  void setHexView(bool value) {
    _isHexView = value;
    notifyListeners();
  }

  void toggleTimestamps() {
    _showTimestamps = !_showTimestamps;
    notifyListeners();
  }

  void toggleDirectionTags() {
    _showDirectionTags = !_showDirectionTags;
    notifyListeners();
  }

  void toggleAutoPager() {
    _pacingConfig = _pacingConfig.copyWith(
      autoPagerEnabled: !_pacingConfig.autoPagerEnabled,
    );
    notifyListeners();
  }

  void setAutoScroll(bool value) {
    _autoScroll = value;
    notifyListeners();
  }

  void toggleMacroSidebar() {
    _isMacroSidebarOpen = !_isMacroSidebarOpen;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void toggleHexEscape() {
    _pacingConfig = _pacingConfig.copyWith(
      hexEscapeEnabled: !_pacingConfig.hexEscapeEnabled,
    );
    notifyListeners();
  }

  void setLineEnding(LineEnding ending) {
    _pacingConfig = _pacingConfig.copyWith(lineEnding: ending);
    notifyListeners();
  }

  void dismissError() {
    _lastError = null;
    notifyListeners();
  }

  Future<void> toggleConnect() async {
    if (_isConnecting) return;
    if (_isConnected) {
      await disconnect();
    } else {
      await connect();
    }
  }

  Future<void> connect() async {
    if (_isConnected || _isConnecting) return;
    _lastError = null;
    _isConnecting = true;
    notifyListeners();

    try {
      final transport = _createTransport();
      await _attachAndConnect(transport);
      _appendSystemEntry('Connected to ${transport.displayEndpoint}');
    } catch (e) {
      _lastError = e.toString();
      await _cleanupTransport();
    } finally {
      _isConnecting = false;
      notifyListeners();
    }
  }

  ConsoleTransport _createTransport() {
    switch (_transportType) {
      case ConsoleTransportType.serial:
        final port = _selectedPort;
        if (port == null) {
          throw StateError('No serial port selected. Connect an adapter and refresh.');
        }
        return SerialTransport(portName: port.portName, config: _serialConfig);
      case ConsoleTransportType.tcp:
        return TcpTransport(
          host: _networkConfig.host,
          port: _networkConfig.port,
          sourceAddress: _selectedAdapter?.ipAddress,
        );
      case ConsoleTransportType.udp:
        return UdpTransport(
          host: _networkConfig.host,
          port: _networkConfig.port,
          sourceAddress: _selectedAdapter?.ipAddress,
        );
      case ConsoleTransportType.osc:
        return OscTransport(
          host: _networkConfig.host,
          port: _networkConfig.port,
          sourceAddress: _selectedAdapter?.ipAddress,
        );
      case ConsoleTransportType.telnet:
        return TelnetTransport(
          host: _networkConfig.host,
          port: _networkConfig.port,
          sourceAddress: _selectedAdapter?.ipAddress,
        );
      case ConsoleTransportType.ssh:
        return SshTransport(
          host: _networkConfig.host,
          port: _networkConfig.port,
          username: _networkConfig.username,
          password: _networkConfig.password,
          sourceAddress: _selectedAdapter?.ipAddress,
        );
      case ConsoleTransportType.demo:
        return DemoConsoleTransport();
    }
  }

  Future<void> _attachAndConnect(ConsoleTransport transport) async {
    _transport = transport;
    _rxSub = transport.rxStream.listen(_handleRxBytes);
    _errSub = transport.errorStream.listen((err) {
      _lastError = err;
      notifyListeners();
    });
    await transport.connect();
    _transmitter.attachTransport(transport);
    _isConnected = true;
  }

  Future<void> disconnect() async {
    _transmitter.abort();
    _flushRxBuffer();
    final endpoint = _transport?.displayEndpoint;
    await _cleanupTransport();
    if (!_isDemoMode && endpoint != null) {
      _appendSystemEntry('Disconnected from $endpoint');
    }
    notifyListeners();
  }

  Future<void> _cleanupTransport() async {
    _rxFlushTimer?.cancel();
    _rxFlushTimer = null;
    _rxLineBuffer.clear();
    _transmitter.attachTransport(null);
    await _rxSub?.cancel();
    _rxSub = null;
    await _errSub?.cancel();
    _errSub = null;
    final t = _transport;
    _transport = null;
    _isConnected = false;
    if (t != null) {
      try {
        await t.disconnect();
        await t.dispose();
      } catch (_) {}
    }
  }

  void _handleRxBytes(Uint8List bytes) {
    if (bytes.isEmpty) return;
    _rxBytes += bytes.length;

    if (_transportType == ConsoleTransportType.osc) {
      final decodedText =
          OscCodec.tryFormat(bytes) ?? utf8.decode(bytes, allowMalformed: true);
      _transmitter.notifyRxText(decodedText, _pacingConfig);
      _appendEntry(
        ConsoleEntry(
          id: _nextEntryId++,
          timestamp: DateTime.now(),
          direction: ConsoleDirection.rx,
          rawBytes: bytes,
          text: decodedText,
        ),
      );
      return;
    }

    final decodedChunk = utf8.decode(bytes, allowMalformed: true);
    _transmitter.notifyRxText(decodedChunk, _pacingConfig);

    for (final b in bytes) {
      if (b == 0x0A) {
        _rxLineBuffer.add(b);
        _flushRxBuffer();
      } else {
        _rxLineBuffer.add(b);
      }
    }

    _rxFlushTimer?.cancel();
    if (_rxLineBuffer.isNotEmpty) {
      _rxFlushTimer = Timer(const Duration(milliseconds: 40), _flushRxBuffer);
    }
    notifyListeners();
  }

  void _flushRxBuffer() {
    _rxFlushTimer?.cancel();
    _rxFlushTimer = null;
    if (_rxLineBuffer.isEmpty) return;
    final raw = Uint8List.fromList(_rxLineBuffer);
    _rxLineBuffer.clear();
    var text = utf8.decode(raw, allowMalformed: true);
    text = text.replaceAll('\r\n', '').replaceAll('\r', '').replaceAll('\n', '');
    if (text.isEmpty && raw.every((b) => b == 0x0D || b == 0x0A)) {
      return;
    }
    _appendEntry(
      ConsoleEntry(
        id: _nextEntryId++,
        timestamp: DateTime.now(),
        direction: ConsoleDirection.rx,
        rawBytes: raw,
        text: text,
      ),
    );
  }

  void _handleTxBytes(Uint8List bytes) {
    _txBytes += bytes.length;
    notifyListeners();
  }

  void _appendEntry(ConsoleEntry entry) {
    _entries.add(entry);
    if (_entries.length > _maxEntries) {
      _entries.removeRange(0, _entries.length - _maxEntries);
    }
    if (!_isDemoMode) {
      _sessionLogService.appendEntry(entry);
    }
    notifyListeners();
  }

  void _appendSystemEntry(String message) {
    _appendEntry(
      ConsoleEntry(
        id: _nextEntryId++,
        timestamp: DateTime.now(),
        direction: ConsoleDirection.system,
        rawBytes: Uint8List.fromList(utf8.encode(message)),
        text: message,
      ),
    );
  }

  Future<void> sendBufferedCommand(String command) async {
    if (!_isConnected) return;
    if (command.isNotEmpty) {
      _recordHistory(command);
    }
    final rawPreview =
        (_transportType == ConsoleTransportType.osc &&
                !_pacingConfig.hexEscapeEnabled)
            ? OscCodec.encodeLine(command)
            : Uint8List.fromList(utf8.encode(command));
    _appendEntry(
      ConsoleEntry(
        id: _nextEntryId++,
        timestamp: DateTime.now(),
        direction: ConsoleDirection.tx,
        rawBytes: rawPreview,
        text: command.isEmpty ? '<${_pacingConfig.lineEnding.shortLabel}>' : command,
      ),
    );
    await _transmitter.sendCommand(command, _pacingConfig);
  }

  Future<void> sendMultiLineScript(String script) async {
    if (!_isConnected || script.trim().isEmpty) return;
    final lines = script.split(RegExp(r'\r\n|\r|\n'));
    _appendSystemEntry(
      'Pacing ${lines.length} line(s) (${_pacingConfig.interCharDelayMs}ms/ch, ${_pacingConfig.interLineDelayMs}ms/line)...',
    );
    await _transmitter.sendMultiLine(script, _pacingConfig);
  }

  Future<void> sendLiveKeystroke(String text) async {
    if (!_isConnected || text.isEmpty) return;
    final bytes = Uint8List.fromList(utf8.encode(text));
    await _transmitter.sendRawBytes(bytes);
  }

  Future<void> sendControlBytes(List<int> bytes, String label) async {
    if (!_isConnected) return;
    final raw = Uint8List.fromList(bytes);
    _appendEntry(
      ConsoleEntry(
        id: _nextEntryId++,
        timestamp: DateTime.now(),
        direction: ConsoleDirection.tx,
        rawBytes: raw,
        text: '<$label>',
      ),
    );
    await _transmitter.sendRawBytes(raw);
  }

  Future<void> sendBreak() async {
    final transport = _transport;
    if (!_isConnected || transport == null) return;
    _appendSystemEntry('Sent Serial Break (250ms)');
    await transport.sendBreak();
  }

  void togglePausePacing() {
    if (_pacingProgress.isPaused) {
      _transmitter.resume();
    } else {
      _transmitter.pause();
    }
  }

  void abortPacing() {
    _transmitter.abort();
    _appendSystemEntry('Multi-line transmission aborted');
  }

  void clearTranscript() {
    _entries.clear();
    _txBytes = 0;
    _rxBytes = 0;
    notifyListeners();
  }

  // Command history
  void _recordHistory(String command) {
    _commandHistory.remove(command);
    _commandHistory.add(command);
    if (_commandHistory.length > 200) {
      _commandHistory.removeAt(0);
    }
    _historyCursor = -1;
    _saveHistory();
  }

  String? historyPrevious(String currentText) {
    if (_commandHistory.isEmpty) return null;
    if (_historyCursor == -1) {
      _historyCursor = _commandHistory.length - 1;
    } else if (_historyCursor > 0) {
      _historyCursor--;
    }
    return _commandHistory[_historyCursor];
  }

  String? historyNext() {
    if (_commandHistory.isEmpty || _historyCursor == -1) return null;
    if (_historyCursor < _commandHistory.length - 1) {
      _historyCursor++;
      return _commandHistory[_historyCursor];
    }
    _historyCursor = -1;
    return '';
  }

  Future<void> _loadHistory() async {
    try {
      final dir = SuitePaths.appDataDir('console-scout');
      final file = File(p.join(dir, 'command_history.json'));
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        _commandHistory
          ..clear()
          ..addAll(decoded.whereType<String>());
      }
    } catch (_) {}
  }

  Future<void> _saveHistory() async {
    try {
      final dir = Directory(SuitePaths.appDataDir('console-scout'));
      await dir.create(recursive: true);
      final file = File(p.join(dir.path, 'command_history.json'));
      await file.writeAsString(jsonEncode(_commandHistory));
    } catch (_) {}
  }

  // Macros
  Future<void> _loadMacros() async {
    _macros = await _macroRepository.loadMacros();
    _customGroups = await _macroRepository.loadMacroGroups();
    notifyListeners();
  }

  Future<void> addMacroGroup(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final lower = trimmed.toLowerCase();
    if (macroGroups.any((g) => g.toLowerCase() == lower)) return;
    _customGroups = [..._customGroups, trimmed];
    notifyListeners();
    await _macroRepository.saveMacroGroups(_customGroups);
  }

  Future<void> deleteEmptyMacroGroup(String groupName) async {
    final lower = groupName.trim().toLowerCase();
    final hasMacros = _macros.any((m) => m.group.trim().toLowerCase() == lower);
    if (hasMacros) return;
    _customGroups = _customGroups
        .where((g) => g.trim().toLowerCase() != lower)
        .toList(growable: false);
    notifyListeners();
    await _macroRepository.saveMacroGroups(_customGroups);
  }

  Future<void> addMacro(ConsoleMacro macro) async {
    _macros = [..._macros, macro];
    await _macroRepository.saveMacros(_macros);
    notifyListeners();
  }

  Future<void> deleteMacro(ConsoleMacro macro) async {
    _macros = _macros.where((m) => m.id != macro.id).toList(growable: false);
    await _macroRepository.saveMacros(_macros);
    notifyListeners();
  }

  Future<void> sendMacro(ConsoleMacro macro) async {
    if (!_isConnected) return;
    final effectiveConfig = _pacingConfig.copyWith(
      hexEscapeEnabled: macro.hexEscape,
      lineEnding: macro.lineEnding,
    );
    final rawPreview =
        (_transportType == ConsoleTransportType.osc && !macro.hexEscape)
            ? OscCodec.encodeLine(macro.command)
            : Uint8List.fromList(utf8.encode(macro.command));
    _appendEntry(
      ConsoleEntry(
        id: _nextEntryId++,
        timestamp: DateTime.now(),
        direction: ConsoleDirection.tx,
        rawBytes: rawPreview,
        text: macro.command,
      ),
    );
    await _transmitter.sendCommand(macro.command, effectiveConfig);
  }

  Future<String?> importMacrosFromFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (files.isEmpty || files.first.path == null) return null;
    final content = await File(files.first.path!).readAsString();
    final imported = MacroRepository.importJson(content);
    if (imported.isEmpty) return 'No valid macros found in file.';
    _macros = [..._macros, ...imported];
    await _macroRepository.saveMacros(_macros);
    notifyListeners();
    return 'Imported ${imported.length} macros.';
  }

  Future<String?> exportMacrosToFile() async {
    final bytes = Uint8List.fromList(utf8.encode(MacroRepository.exportJson(_macros)));
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Export Macros JSON',
      fileName: 'console_scout_macros.json',
      bytes: bytes,
    );
    if (uri == null) return null;
    return 'Saved macros to ${uri.toFilePath()}';
  }

  // Export & Auto-logging
  Future<String?> handleExportAction(String action) async {
    switch (action) {
      case 'copy_transcript':
        final text = SessionLogService.formatAsText(
          _entries,
          includeTimestamps: _showTimestamps,
          includeTags: _showDirectionTags,
          stripAnsi: true,
        );
        await Clipboard.setData(ClipboardData(text: text));
        return 'Transcript copied to clipboard.';
      case 'export_log':
      case 'export_txt':
        final ext = action == 'export_log' ? 'log' : 'txt';
        final text = SessionLogService.formatAsText(
          _entries,
          includeTimestamps: _showTimestamps,
          includeTags: _showDirectionTags,
          stripAnsi: action == 'export_txt',
        );
        final uri = await FilePicker.saveFile(
          dialogTitle: 'Export Console Transcript',
          fileName: 'console_scout_transcript.$ext',
          bytes: Uint8List.fromList(utf8.encode(text)),
        );
        if (uri == null) return null;
        return 'Exported transcript to ${uri.toFilePath()}';
      case 'export_csv':
        final csv = SessionLogService.formatAsCsv(_entries);
        final uri = await FilePicker.saveFile(
          dialogTitle: 'Export Console Transcript CSV',
          fileName: 'console_scout_transcript.csv',
          bytes: Uint8List.fromList(utf8.encode(csv)),
        );
        if (uri == null) return null;
        return 'Exported CSV to ${uri.toFilePath()}';
      case 'toggle_autolog':
        if (_sessionLogService.isAutoLogging) {
          await _sessionLogService.stopAutoLog();
          notifyListeners();
          return 'Auto-logging stopped.';
        } else {
          final logPath = await _sessionLogService.startAutoLog();
          notifyListeners();
          return 'Auto-logging to $logPath';
        }
      default:
        return null;
    }
  }

  // Demo Walkthrough Lifecycle (strictly in-memory, auto-cleared on exit)
  Future<void> startDemoWalkthrough() async {
    if (_isConnected && !_isDemoMode) return;
    await disconnect();
    clearTranscript();
    _lastError = null;
    _isDemoMode = true;
    notifyListeners();

    final demoTransport = DemoConsoleTransport();
    await _attachAndConnect(demoTransport);
    _appendSystemEntry(
      'Demo Console Active — type "help", "show version", "show running-config", or "\\x02PON\\x03"',
    );
    notifyListeners();
  }

  Future<void> endDemoWalkthrough() async {
    if (!_isDemoMode) return;
    _isDemoMode = false;
    await disconnect();
    clearTranscript();
    _lastError = null;
    notifyListeners();
  }

  Future<void> shutdown() async {
    _transmitter.abort();
    await _cleanupTransport();
    await _sessionLogService.stopAutoLog();
  }

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _progressSub?.cancel();
    _rxFlushTimer?.cancel();
    _transmitter.dispose();
    super.dispose();
  }
}
