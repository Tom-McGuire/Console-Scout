import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:network_suite_shared/network_suite_shared.dart';
import 'package:provider/provider.dart';

import 'domain/models/launch_adapter_config.dart';
import 'ui/features/main/main_screen.dart';
import 'ui/features/main/main_view_model.dart';
import 'ui/theme/app_theme.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  final adapterConfig = LaunchAdapterConfig.fromArgs(args);

  try {
    await SharedDeviceDatabase.instance.init();
    final mode = await SharedDeviceDatabase.instance.getThemeMode();
    AppTheme.isDark = (mode != 'light');
  } catch (e) {
    debugPrint('Shared device database fallback: $e');
  }

  runApp(ConsoleScoutApp(initialAdapterConfig: adapterConfig));
}

class ConsoleScoutApp extends StatefulWidget {
  const ConsoleScoutApp({
    super.key,
    this.initialAdapterConfig,
  });

  final LaunchAdapterConfig? initialAdapterConfig;

  @override
  State<ConsoleScoutApp> createState() => _ConsoleScoutAppState();
}

class _ConsoleScoutAppState extends State<ConsoleScoutApp>
    with WidgetsBindingObserver {
  late final MainViewModel _viewModel;
  StreamSubscription<void>? _dbSub;
  String _themeMode = AppTheme.isDark ? 'dark' : 'light';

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
    await _viewModel.shutdown();
    return AppExitResponse.exit;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dbSub?.cancel();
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
