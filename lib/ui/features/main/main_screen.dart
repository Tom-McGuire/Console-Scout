import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/console_macro.dart';
import '../../../domain/models/pacing_config.dart';
import '../../theme/app_theme.dart';
import '../../widgets/buffered_input_bar.dart';
import '../../widgets/console_toolbar.dart';
import '../../widgets/console_transcript_view.dart';
import '../../widgets/guided_tour_overlay.dart';
import '../../widgets/macro_sidebar.dart';
import '../../widgets/multi_line_paste_dialog.dart';
import '../../widgets/pacing_settings_dialog.dart';
import '../../widgets/serial_settings_dialog.dart';
import '../../widgets/status_pacing_banner.dart';
import '../../widgets/top_control_bar.dart';
import '../../widgets/user_manual_dialog.dart';
import 'main_view_model.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final TextEditingController _inputController = TextEditingController();

  final GlobalKey _topBarKey = GlobalKey();
  final GlobalKey _modePacingKey = GlobalKey();
  final GlobalKey _toolbarKey = GlobalKey();
  final GlobalKey _transcriptKey = GlobalKey();
  final GlobalKey _macroSidebarKey = GlobalKey();
  final GlobalKey _inputBarKey = GlobalKey();

  bool _isTourActive = false;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  List<GuidedTourStep> _buildTourSteps(MainViewModel vm) {
    return [
      GuidedTourStep(
        targetKey: _topBarKey,
        title: '1. Transport & Connection Bar',
        description:
            'Select Serial, Raw TCP, Telnet, or SSH, pick your USB-Serial adapter (FTDI/CP210x/CH340) or host:port, and click Connect.',
      ),
      GuidedTourStep(
        targetKey: _modePacingKey,
        title: '2. Buffered vs Live Mode & Character Pacing',
        description:
            'Configure inter-character delay (0–100ms) and inter-line delay so legacy hardware UARTs never drop bytes during pastes.',
      ),
      GuidedTourStep(
        targetKey: _toolbarKey,
        title: '3. Raw Control Keys & Hex/ASCII View',
        description:
            'Send Ctrl+C, Ctrl+Z, ESC, Tab, Space, or Serial Break immediately, toggle Hex + ASCII dump view, or enable --More-- Auto-Pager.',
      ),
      GuidedTourStep(
        targetKey: _transcriptKey,
        title: '4. ANSI Transcript & Hex Dump',
        description:
            'High-speed virtualized console output with ANSI color rendering, optional timestamps, TX/RX direction badges, and live search.',
        onStepEnter: () async {
          if (vm.isConnected && vm.isDemoMode) {
            await vm.sendBufferedCommand('show version');
          }
        },
      ),
      GuidedTourStep(
        targetKey: _macroSidebarKey,
        title: '5. Macro & Snippet Drawer',
        description:
            'Store reusable Cisco, Netgear, and RS-232 projector commands. Stage them into the command buffer or send paced with one click.',
        onStepEnter: () {
          if (!vm.isMacroSidebarOpen) {
            vm.toggleMacroSidebar();
          }
        },
      ),
      GuidedTourStep(
        targetKey: _inputBarKey,
        title: '6. Line-Buffered Command Bar',
        description:
            'Compose and edit full commands locally with ↑/↓ history, toggle \\x02 Hex Escapes, or paste multi-line configs — nothing transmits until Enter.',
      ),
    ];
  }

  Future<void> _startDemo(MainViewModel vm) async {
    await vm.startDemoWalkthrough();
    if (!mounted) return;
    setState(() {
      _isTourActive = true;
    });
  }

  Future<void> _endDemo(MainViewModel vm) async {
    setState(() {
      _isTourActive = false;
    });
    _inputController.clear();
    await vm.endDemoWalkthrough();
  }

  void _openSerialSettings(MainViewModel vm) {
    showDialog<void>(
      context: context,
      builder: (_) => SerialSettingsDialog(
        transportType: vm.transportType,
        initialSerialConfig: vm.serialConfig,
        initialNetworkConfig: vm.networkConfig,
        onSave: vm.updateConnectionConfigs,
      ),
    );
  }

  void _openPacingSettings(MainViewModel vm) {
    showDialog<void>(
      context: context,
      builder: (_) => PacingSettingsDialog(
        initialConfig: vm.pacingConfig,
        onSave: vm.updatePacingConfig,
      ),
    );
  }

  void _openMultiLinePaste(MainViewModel vm) {
    showDialog<void>(
      context: context,
      builder: (_) => MultiLinePasteDialog(
        pacingConfig: vm.pacingConfig,
        isConnected: vm.isConnected,
        onSendPaced: (script) {
          vm.sendMultiLineScript(script);
        },
      ),
    );
  }

  void _openUserManual() {
    showDialog<void>(
      context: context,
      builder: (_) => const UserManualDialog(),
    );
  }

  static const String _newGroupSentinel = '__new_group__';

  void _openAddGroupDialog(MainViewModel vm) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'New Macro Group',
          style: TextStyle(color: AppTheme.textPrimary, fontSize: 16),
        ),
        content: SizedBox(
          width: 340,
          child: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Group Name',
              hintText: 'e.g., Lighting Consoles',
            ),
            onSubmitted: (_) {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              vm.addMacroGroup(name);
              Navigator.of(ctx).pop();
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              vm.addMacroGroup(name);
              Navigator.of(ctx).pop();
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  void _openAddMacroDialog(MainViewModel vm, {String? initialGroup}) {
    final existingGroups = vm.macroGroups;
    String selectedGroup;
    if (initialGroup != null && existingGroups.contains(initialGroup)) {
      selectedGroup = initialGroup;
    } else if (existingGroups.isNotEmpty) {
      selectedGroup = existingGroups.first;
    } else {
      selectedGroup = _newGroupSentinel;
    }

    final newGroupController = TextEditingController();
    final nameController = TextEditingController();
    final cmdController = TextEditingController();
    var hexEscape = false;
    var lineEnding = LineEnding.crlf;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            'Add Macro',
            style: TextStyle(color: AppTheme.textPrimary, fontSize: 16),
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedGroup,
                  decoration: const InputDecoration(labelText: 'Group'),
                  items: [
                    ...existingGroups.map(
                      (g) => DropdownMenuItem(value: g, child: Text(g)),
                    ),
                    const DropdownMenuItem(
                      value: _newGroupSentinel,
                      child: Text('+ New Group...'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setDialogState(() => selectedGroup = v);
                    }
                  },
                ),
                if (selectedGroup == _newGroupSentinel) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: newGroupController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'New Group Name',
                      hintText: 'e.g., Lighting Consoles',
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: cmdController,
                  style: const TextStyle(fontFamily: AppTheme.monoFontFamily),
                  decoration: const InputDecoration(labelText: 'Command'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Checkbox(
                      value: hexEscape,
                      onChanged: (v) =>
                          setDialogState(() => hexEscape = v ?? false),
                    ),
                    Text(
                      'Hex Escapes (\\x02)',
                      style:
                          TextStyle(color: AppTheme.textPrimary, fontSize: 12),
                    ),
                    const Spacer(),
                    DropdownButton<LineEnding>(
                      value: lineEnding,
                      items: LineEnding.values
                          .map(
                            (e) => DropdownMenuItem(
                              value: e,
                              child: Text(e.shortLabel),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setDialogState(() => lineEnding = v);
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final name = nameController.text.trim();
                final cmd = cmdController.text;
                if (name.isEmpty) return;
                final resolvedGroup = selectedGroup == _newGroupSentinel
                    ? (newGroupController.text.trim().isEmpty
                        ? 'Custom'
                        : newGroupController.text.trim())
                    : selectedGroup;
                vm.addMacroGroup(resolvedGroup);
                vm.addMacro(
                  ConsoleMacro(
                    id: 'macro_${DateTime.now().microsecondsSinceEpoch}',
                    group: resolvedGroup,
                    name: name,
                    command: cmd,
                    hexEscape: hexEscape,
                    lineEnding: lineEnding,
                  ),
                );
                Navigator.of(ctx).pop();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleExportAction(MainViewModel vm, String action) async {
    final msg = await vm.handleExportAction(action);
    if (!mounted || msg == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  Future<void> _handleImportMacros(MainViewModel vm) async {
    final msg = await vm.importMacrosFromFile();
    if (!mounted || msg == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  Future<void> _handleExportMacros(MainViewModel vm) async {
    final msg = await vm.exportMacrosToFile();
    if (!mounted || msg == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MainViewModel>();

    return GuidedTourOverlay(
      isActive: _isTourActive,
      steps: _buildTourSteps(vm),
      onFinish: () => _endDemo(vm),
      child: Scaffold(
        backgroundColor: AppTheme.scaffoldBg,
        body: Column(
          children: [
            TopControlBar(
              barKey: _topBarKey,
              modePacingKey: _modePacingKey,
              transportType: vm.transportType,
              onTransportChanged: vm.setTransportType,
              availablePorts: vm.availablePorts,
              selectedPort: vm.selectedPort,
              onPortChanged: vm.selectPort,
              onRefreshPorts: vm.refreshPorts,
              availableAdapters: vm.availableAdapters,
              selectedAdapter: vm.selectedAdapter,
              onAdapterChanged: vm.selectNetworkAdapter,
              onRefreshAdapters: vm.refreshNetworkAdapters,
              serialConfig: vm.serialConfig,
              networkConfig: vm.networkConfig,
              onHostChanged: vm.updateHost,
              onPortNumberChanged: vm.updatePortNumber,
              onOpenSerialSettings: () => _openSerialSettings(vm),
              isConnected: vm.isConnected,
              isConnecting: vm.isConnecting,
              onToggleConnect: vm.toggleConnect,
              isLiveMode: vm.isLiveMode,
              onToggleLiveMode: vm.toggleLiveMode,
              pacingConfig: vm.pacingConfig,
              onOpenPacingSettings: () => _openPacingSettings(vm),
              isMacroSidebarOpen: vm.isMacroSidebarOpen,
              onToggleMacroSidebar: vm.toggleMacroSidebar,
              isDemoMode: vm.isDemoMode,
              onToggleDemoMode: () {
                if (vm.isDemoMode) {
                  _endDemo(vm);
                } else {
                  _startDemo(vm);
                }
              },
              onOpenUserManual: _openUserManual,
              onClearTranscript: vm.clearTranscript,
              isAutoLogEnabled: vm.isAutoLogEnabled,
              onExportAction: (action) => _handleExportAction(vm, action),
            ),
            StatusPacingBanner(
              lastError: vm.lastError,
              onDismissError: vm.dismissError,
              pacingProgress: vm.pacingProgress,
              onTogglePausePacing: vm.togglePausePacing,
              onAbortPacing: vm.abortPacing,
            ),
            ConsoleToolbar(
              toolbarKey: _toolbarKey,
              isConnected: vm.isConnected,
              onSendControlBytes: vm.sendControlBytes,
              onSendBreak: vm.sendBreak,
              isHexView: vm.isHexView,
              onToggleHexView: vm.setHexView,
              showTimestamps: vm.showTimestamps,
              onToggleTimestamps: vm.toggleTimestamps,
              showDirectionTags: vm.showDirectionTags,
              onToggleDirectionTags: vm.toggleDirectionTags,
              autoPagerEnabled: vm.pacingConfig.autoPagerEnabled,
              onToggleAutoPager: vm.toggleAutoPager,
              searchQuery: vm.searchQuery,
              onSearchChanged: vm.setSearchQuery,
            ),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    key: _transcriptKey,
                    child: ConsoleTranscriptView(
                      entries: vm.filteredEntries,
                      isHexView: vm.isHexView,
                      showTimestamps: vm.showTimestamps,
                      showDirectionTags: vm.showDirectionTags,
                      autoScroll: vm.autoScroll,
                      onAutoScrollChanged: vm.setAutoScroll,
                      searchQuery: vm.searchQuery,
                      onStartDemo: () => _startDemo(vm),
                    ),
                  ),
                  if (vm.isMacroSidebarOpen)
                    KeyedSubtree(
                      key: _macroSidebarKey,
                      child: MacroSidebar(
                        groups: vm.macroGroups,
                        macros: vm.macros,
                        isConnected: vm.isConnected,
                        onStageMacro: (macro) {
                          _inputController.text = macro.command;
                          _inputController.selection = TextSelection.collapsed(
                            offset: macro.command.length,
                          );
                        },
                        onSendMacro: vm.sendMacro,
                        onDeleteMacro: vm.deleteMacro,
                        onAddMacro: (group) =>
                            _openAddMacroDialog(vm, initialGroup: group),
                        onAddGroup: () => _openAddGroupDialog(vm),
                        onDeleteEmptyGroup: vm.deleteEmptyMacroGroup,
                        onImportMacros: () => _handleImportMacros(vm),
                        onExportMacros: () => _handleExportMacros(vm),
                      ),
                    ),
                ],
              ),
            ),
            KeyedSubtree(
              key: _inputBarKey,
              child: BufferedInputBar(
                controller: _inputController,
                isConnected: vm.isConnected,
                isLiveMode: vm.isLiveMode,
                pacingConfig: vm.pacingConfig,
                endpointLabel: vm.endpointLabel,
                txBytes: vm.txBytes,
                rxBytes: vm.rxBytes,
                onSendCommand: () {
                  final cmd = _inputController.text;
                  _inputController.clear();
                  vm.sendBufferedCommand(cmd);
                },
                onLiveKeystroke: vm.sendLiveKeystroke,
                onHistoryPrevious: () {
                  final prev = vm.historyPrevious(_inputController.text);
                  if (prev != null) {
                    _inputController.text = prev;
                    _inputController.selection = TextSelection.collapsed(
                      offset: prev.length,
                    );
                  }
                },
                onHistoryNext: () {
                  final next = vm.historyNext();
                  if (next != null) {
                    _inputController.text = next;
                    _inputController.selection = TextSelection.collapsed(
                      offset: next.length,
                    );
                  }
                },
                onToggleHexEscape: vm.toggleHexEscape,
                onLineEndingChanged: vm.setLineEnding,
                onOpenMultiLinePaste: () => _openMultiLinePaste(vm),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
