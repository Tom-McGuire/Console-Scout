import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:network_suite_shared/network_suite_shared.dart';
import 'package:provider/provider.dart';

import 'cli/console_scout_cli_runner.dart';
import 'domain/models/launch_adapter_config.dart';
import 'ui/features/main/main_screen.dart';
import 'ui/features/main/main_view_model.dart';
import 'ui/theme/app_theme.dart';

String? _readArgValue(List<String> args, String flag) {
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == flag && i + 1 < args.length) {
      return args[i + 1].trim();
    }
    if (arg.startsWith('$flag=')) {
      return arg.substring(flag.length + 1).trim();
    }
  }
  return null;
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  final dataDir = _readArgValue(args, '--data-dir');
  if (dataDir != null && dataDir.isNotEmpty) {
    SuitePaths.setDataDirOverride(dataDir);
  }

  final adapterConfig = LaunchAdapterConfig.fromArgs(args);
  final controlPortStr = _readArgValue(args, '--control-port');
  final controlPort =
      controlPortStr != null ? int.tryParse(controlPortStr) : null;
  final controlHost = _readArgValue(args, '--control-host') ?? '127.0.0.1';
  final controlToken =
      _readArgValue(args, '--control-token') ??
      Platform.environment['SCOUT_CONTROL_TOKEN'];

  try {
    await SharedDeviceDatabase.instance.init();
    final mode = await SharedDeviceDatabase.instance.getThemeMode();
    AppTheme.isDark = (mode != 'light');
  } catch (e) {
    debugPrint('Shared device database fallback: $e');
  }

  runApp(
    ConsoleScoutApp(
      initialAdapterConfig: adapterConfig,
      controlPort: controlPort,
      controlHost: controlHost,
      controlToken: controlToken,
    ),
  );
}

class ConsoleScoutApp extends StatefulWidget {
  const ConsoleScoutApp({
    super.key,
    this.initialAdapterConfig,
    this.controlPort,
    this.controlHost = '127.0.0.1',
    this.controlToken,
  });

  final LaunchAdapterConfig? initialAdapterConfig;
  final int? controlPort;
  final String controlHost;
  final String? controlToken;

  @override
  State<ConsoleScoutApp> createState() => _ConsoleScoutAppState();
}

class _ConsoleScoutAppState extends State<ConsoleScoutApp>
    with WidgetsBindingObserver {
  late final MainViewModel _viewModel;
  StreamSubscription<void>? _dbSub;
  String _themeMode = AppTheme.isDark ? 'dark' : 'light';
  SuiteControlServer? _controlServer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _viewModel = MainViewModel(
      initialAdapterConfig: widget.initialAdapterConfig,
    );
    _syncTheme();
    _dbSub = SharedDeviceDatabase.instance.onDatabaseChanged.listen(
      (_) => _syncTheme(),
    );
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      unawaited(_startControlServer());
    }
  }

  Future<void> _startControlServer() async {
    final server = SuiteControlServer(
      appId: 'console-scout',
      version: consoleScoutVersion,
      port: widget.controlPort ?? SuiteControlPorts.consoleScout,
      host: widget.controlHost,
      mode: 'gui',
      authToken: widget.controlToken,
      runtimeRegistry: SuiteRuntimeRegistry(),
      onStatus: () => {
        'connected': _viewModel.isConnected,
        'transport': _viewModel.transportType.name,
        'endpoint': _viewModel.endpointLabel,
        'isDemoMode': _viewModel.isDemoMode,
        'isLiveMode': _viewModel.isLiveMode,
        'txBytes': _viewModel.txBytes,
        'rxBytes': _viewModel.rxBytes,
        'entryCount': _viewModel.filteredEntries.length,
        'macroCount': _viewModel.macros.length,
        'selectedAdapter': _viewModel.selectedAdapter?.ipAddress,
      },
      onCapabilities: () => {
        'appId': 'console-scout',
        'appName': 'Console Scout',
        'version': consoleScoutVersion,
        'mode': 'gui',
        'defaultControlPort': SuiteControlPorts.consoleScout,
        'transports': const ['serial', 'tcp', 'udp', 'osc', 'telnet', 'ssh'],
      },
      onResults: () {
        final entries = _viewModel.filteredEntries;
        final start = entries.length > 200 ? entries.length - 200 : 0;
        final tail = entries.sublist(start);
        return {
          'totalCount': entries.length,
          'txBytes': _viewModel.txBytes,
          'rxBytes': _viewModel.rxBytes,
          'entries': tail
              .map(
                (e) => {
                  'id': e.id,
                  'timestampUtc': e.timestamp.toUtc().toIso8601String(),
                  'direction': e.direction.tag,
                  'text': e.text,
                  'byteLength': e.rawBytes.length,
                },
              )
              .toList(growable: false),
        };
      },
      onShutdown: () async {
        await _teardownRuntime();
        exit(0);
      },
    );

    try {
      await server.start();
      _controlServer = server;
    } catch (e) {
      debugPrint('SuiteControlServer startup warning: $e');
    }
  }

  Future<void> _teardownRuntime() async {
    try {
      await _controlServer?.stop();
      _controlServer = null;
    } catch (_) {}
    try {
      await _viewModel.shutdown();
    } catch (_) {}
    try {
      if (SharedDeviceDatabase.instance.isInitialized) {
        SharedDeviceDatabase.instance.close();
      }
    } catch (_) {}
  }

  Future<void> _syncTheme() async {
    try {
      if (!SharedDeviceDatabase.instance.isInitialized) return;
      final mode = await SharedDeviceDatabase.instance.getThemeMode();
      if (mounted && mode != _themeMode) {
        setState(() {
          _themeMode = mode;
          AppTheme.isDark = (mode == 'dark');
        });
      }
    } catch (_) {}
  }

  @override
  Future<AppExitResponse> didRequestAppExit() async {
    await _teardownRuntime();
    return AppExitResponse.exit;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dbSub?.cancel();
    unawaited(_controlServer?.stop());
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _viewModel,
      child: MaterialApp(
        title: 'Console Scout',
        debugShowCheckedModeBanner: false,
        themeMode: AppTheme.isDark ? ThemeMode.dark : ThemeMode.light,
        theme: AppTheme.lightTheme(),
        darkTheme: AppTheme.darkTheme(),
        home: KeyedSubtree(
          key: ValueKey(_themeMode),
          child: const MainScreen(),
        ),
      ),
    );
  }
}
