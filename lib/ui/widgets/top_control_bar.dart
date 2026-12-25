import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/console_transport_type.dart';
import '../../domain/models/network_adapter_option.dart';
import '../../domain/models/network_target_config.dart';
import '../../domain/models/pacing_config.dart';
import '../../domain/models/serial_config.dart';
import '../../domain/models/serial_port_info.dart';
import '../theme/app_theme.dart';

class TopControlBar extends StatefulWidget {
  const TopControlBar({
    super.key,
    this.barKey,
    this.modePacingKey,
    required this.transportType,
    required this.onTransportChanged,
    required this.availablePorts,
    required this.selectedPort,
    required this.onPortChanged,
    required this.onRefreshPorts,
    required this.availableAdapters,
    required this.selectedAdapter,
    required this.onAdapterChanged,
    required this.onRefreshAdapters,
    required this.serialConfig,
    required this.networkConfig,
    required this.onHostChanged,
    required this.onPortNumberChanged,
    required this.onOpenSerialSettings,
    required this.isConnected,
    required this.isConnecting,
    required this.onToggleConnect,
    required this.isLiveMode,
    required this.onToggleLiveMode,
    required this.pacingConfig,
    required this.onOpenPacingSettings,
    required this.isMacroSidebarOpen,
    required this.onToggleMacroSidebar,
    required this.isDemoMode,
    required this.onToggleDemoMode,
    required this.onOpenUserManual,
    required this.onClearTranscript,
    required this.isAutoLogEnabled,
    required this.onExportAction,
  });

  final GlobalKey? barKey;
  final GlobalKey? modePacingKey;
  final ConsoleTransportType transportType;
  final ValueChanged<ConsoleTransportType> onTransportChanged;
  final List<SerialPortInfo> availablePorts;
  final SerialPortInfo? selectedPort;
  final ValueChanged<SerialPortInfo?> onPortChanged;
  final VoidCallback onRefreshPorts;
  final List<NetworkAdapterOption> availableAdapters;
  final NetworkAdapterOption? selectedAdapter;
  final ValueChanged<NetworkAdapterOption?> onAdapterChanged;
  final VoidCallback onRefreshAdapters;
  final SerialConfig serialConfig;
  final NetworkTargetConfig networkConfig;
  final ValueChanged<String> onHostChanged;
  final ValueChanged<int> onPortNumberChanged;
  final VoidCallback onOpenSerialSettings;
  final bool isConnected;
  final bool isConnecting;
  final VoidCallback onToggleConnect;
  final bool isLiveMode;
  final VoidCallback onToggleLiveMode;
  final PacingConfig pacingConfig;
  final VoidCallback onOpenPacingSettings;
  final bool isMacroSidebarOpen;
  final VoidCallback onToggleMacroSidebar;
  final bool isDemoMode;
  final VoidCallback onToggleDemoMode;
  final VoidCallback onOpenUserManual;
  final VoidCallback onClearTranscript;
  final bool isAutoLogEnabled;
  final ValueChanged<String> onExportAction;

  @override
  State<TopControlBar> createState() => _TopControlBarState();
}

class _TopControlBarState extends State<TopControlBar> {
  late final TextEditingController _hostController;
  late final TextEditingController _portController;

  @override
  void initState() {
    super.initState();
    _hostController = TextEditingController(text: widget.networkConfig.host);
    _portController = TextEditingController(
      text: widget.networkConfig.port.toString(),
    );
  }

  @override
  void didUpdateWidget(covariant TopControlBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.networkConfig.host != _hostController.text) {
      _hostController.text = widget.networkConfig.host;
    }
    final portText = widget.networkConfig.port.toString();
    if (portText != _portController.text) {
      _portController.text = portText;
    }
  }

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectableTransports = ConsoleTransportType.values
        .where((t) => t != ConsoleTransportType.demo)
        .toList();
    final dropdownTransport =
        widget.transportType == ConsoleTransportType.demo
            ? ConsoleTransportType.serial
            : widget.transportType;

    return Container(
      key: widget.barKey,
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Zone 1: Brand
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.asset(
                          'assets/icons/app_icon.png',
                          width: 32,
                          height: 32,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppTheme.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: AppTheme.accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Icon(
                              Icons.terminal,
                              color: AppTheme.accent,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CONSOLE SCOUT',
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                          Text(
                            'Buffered Serial & Console Terminal',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(width: 14),

                  // Zone 2: Transport & Target
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CompactDropdown<ConsoleTransportType>(
                        value: dropdownTransport,
                        enabled: !widget.isConnected && !widget.isDemoMode,
                        items: selectableTransports
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(t.label),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) widget.onTransportChanged(value);
                        },
                      ),
                      const SizedBox(width: 6),
                      if (!widget.transportType.isNetwork) ...[
                        SizedBox(
                          width: 195,
                          child: _CompactDropdown<SerialPortInfo>(
                            isExpanded: true,
                            value: widget.availablePorts
                                    .contains(widget.selectedPort)
                                ? widget.selectedPort
                                : null,
                            enabled: !widget.isConnected && !widget.isDemoMode,
                            hint: 'No serial ports',
                            items: widget.availablePorts
                                .map(
                                  (p) => DropdownMenuItem(
                                    value: p,
                                    child: Text(
                                      p.displayLabel,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: widget.onPortChanged,
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          onPressed: widget.isConnected || widget.isDemoMode
                              ? null
                              : widget.onRefreshPorts,
                          icon: Icon(
                            Icons.refresh,
                            size: 17,
                            color: AppTheme.textSecondary,
                          ),
                          tooltip: 'Refresh Serial Ports',
                        ),
                      ] else ...[
                        _CompactTextField(
                          width: 132,
                          controller: _hostController,
                          enabled: !widget.isConnected && !widget.isDemoMode,
                          hintText: 'Host / IP',
                          onChanged: widget.onHostChanged,
                        ),
                        const SizedBox(width: 6),
                        _CompactTextField(
                          width: 64,
                          controller: _portController,
                          enabled: !widget.isConnected && !widget.isDemoMode,
                          hintText: 'Port',
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          onChanged: (val) {
                            final parsed = int.tryParse(val);
                            if (parsed != null &&
                                parsed > 0 &&
                                parsed <= 65535) {
                              widget.onPortNumberChanged(parsed);
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 170,
                          child: _CompactDropdown<NetworkAdapterOption?>(
                            isExpanded: true,
                            value: widget.selectedAdapter != null &&
                                    widget.availableAdapters
                                        .contains(widget.selectedAdapter)
                                ? widget.selectedAdapter
                                : null,
                            enabled: !widget.isConnected && !widget.isDemoMode,
                            items: [
                              const DropdownMenuItem<NetworkAdapterOption?>(
                                value: null,
                                child: Text(
                                  'Auto (OS Route)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              ...widget.availableAdapters.map(
                                (a) => DropdownMenuItem<NetworkAdapterOption?>(
                                  value: a,
                                  child: Text(
                                    a.displayLabel,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                            onChanged: widget.onAdapterChanged,
                          ),
                        ),
                        const SizedBox(width: 2),
                        IconButton(
                          onPressed: widget.isConnected || widget.isDemoMode
                              ? null
                              : widget.onRefreshAdapters,
                          icon: Icon(
                            Icons.refresh,
                            size: 17,
                            color: AppTheme.textSecondary,
                          ),
                          tooltip: 'Refresh Network Interfaces',
                        ),
                      ],
                      _BarPillButton(
                        icon: Icons.tune,
                        label: widget.transportType == ConsoleTransportType.ssh
                            ? 'SSH Auth'
                            : widget.serialConfig.shortLabel,
                        onPressed: widget.onOpenSerialSettings,
                        tooltip: 'Serial & Auth Settings',
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),

                  // Zone 3: Connect / Disconnect
                  FilledButton.icon(
                    onPressed: widget.isConnecting || widget.isDemoMode
                        ? null
                        : widget.onToggleConnect,
                    icon: widget.isConnecting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            widget.isConnected
                                ? Icons.link_off
                                : Icons.power_settings_new,
                            size: 16,
                          ),
                    label: Text(
                      widget.isConnecting
                          ? 'Connecting'
                          : (widget.isConnected ? 'Disconnect' : 'Connect'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: widget.isConnected
                          ? AppTheme.error
                          : AppTheme.success,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Zone 4: Mode, Pacing, Macros, Demo, Help
                  Row(
                    key: widget.modePacingKey,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _BarPillButton(
                        icon: widget.isLiveMode
                            ? Icons.flash_on
                            : Icons.edit_note,
                        label: widget.isLiveMode ? 'Live' : 'Buffered',
                        isActive: widget.isLiveMode,
                        activeColor: AppTheme.warning,
                        onPressed: widget.onToggleLiveMode,
                        tooltip: 'Toggle Buffered / Live Keystroke Mode',
                      ),
                      const SizedBox(width: 6),
                      _BarPillButton(
                        icon: Icons.speed,
                        label:
                            'Pacing: ${widget.pacingConfig.interCharDelayMs}ms/ch',
                        onPressed: widget.onOpenPacingSettings,
                        tooltip: 'Character & Line Pacing Settings',
                      ),
                      const SizedBox(width: 6),
                      _BarPillButton(
                        icon: Icons.code,
                        label: 'Macros',
                        isActive: widget.isMacroSidebarOpen,
                        activeColor: AppTheme.accent,
                        onPressed: widget.onToggleMacroSidebar,
                        tooltip: 'Toggle Macros & Snippets Sidebar',
                      ),
                      const SizedBox(width: 6),
                      _BarPillButton(
                        icon: widget.isDemoMode
                            ? Icons.stop_circle_outlined
                            : Icons.play_circle_outline,
                        label: widget.isDemoMode ? 'Exit Demo' : 'Demo',
                        isActive: widget.isDemoMode,
                        activeColor: AppTheme.warning,
                        onPressed: (widget.isConnected && !widget.isDemoMode)
                            ? null
                            : widget.onToggleDemoMode,
                        tooltip: widget.isDemoMode
                            ? 'Exit Interactive Demo'
                            : 'Launch Interactive Demo & Tour',
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: widget.onOpenUserManual,
                        icon: Icon(
                          Icons.help_outline,
                          size: 18,
                          color: AppTheme.textSecondary,
                        ),
                        tooltip: 'User Manual & Quick Reference',
                      ),
                    ],
                  ),
                  const SizedBox(width: 6),

                  // Zone 5: Clear & Export
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: widget.onClearTranscript,
                        icon: Icon(
                          Icons.delete_sweep_outlined,
                          size: 18,
                          color: AppTheme.textSecondary,
                        ),
                        tooltip: 'Clear Transcript',
                      ),
                      PopupMenuButton<String>(
                        onSelected: widget.onExportAction,
                        tooltip: 'Export Log',
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'copy_transcript',
                            child: Text('Copy Transcript'),
                          ),
                          const PopupMenuItem(
                            value: 'export_log',
                            child: Text('Export Raw (.log)'),
                          ),
                          const PopupMenuItem(
                            value: 'export_txt',
                            child: Text('Export Clean (.txt)'),
                          ),
                          const PopupMenuItem(
                            value: 'export_csv',
                            child: Text('Export Timestamped (.csv)'),
                          ),
                          const PopupMenuDivider(),
                          PopupMenuItem(
                            value: 'toggle_autolog',
                            child: Row(
                              children: [
                                Icon(
                                  widget.isAutoLogEnabled
                                      ? Icons.check_box
                                      : Icons.check_box_outline_blank,
                                  size: 16,
                                  color: widget.isAutoLogEnabled
                                      ? AppTheme.accent
                                      : AppTheme.textSecondary,
                                ),
                                const SizedBox(width: 8),
                                const Text('Auto-Log Session'),
                              ],
                            ),
                          ),
                        ],
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceHigh,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppTheme.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.download_outlined,
                                size: 15,
                                color: AppTheme.textSecondary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Export Log',
                                style: TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.arrow_drop_down,
                                size: 16,
                                color: AppTheme.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CompactDropdown<T> extends StatelessWidget {
  const _CompactDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
    this.enabled = true,
    this.hint,
    this.isExpanded = false,
  });

  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final bool enabled;
  final String? hint;
  final bool isExpanded;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          items: items,
          onChanged: enabled ? onChanged : null,
          isDense: true,
          isExpanded: isExpanded,
          dropdownColor: AppTheme.surfaceElevated,
          hint: hint != null
              ? Text(
                  hint!,
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                )
              : null,
          style: TextStyle(
            color: enabled ? AppTheme.textPrimary : AppTheme.textMuted,
            fontSize: 12,
          ),
          icon: Icon(
            Icons.arrow_drop_down,
            size: 18,
            color: AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _BarPillButton extends StatelessWidget {
  const _BarPillButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isActive = false,
    this.activeColor,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool isActive;
  final Color? activeColor;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = activeColor ?? AppTheme.accent;
    final disabled = onPressed == null;
    final child = InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: isActive
              ? effectiveColor.withValues(alpha: 0.16)
              : AppTheme.surfaceHigh,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isActive
                ? effectiveColor.withValues(alpha: 0.7)
                : AppTheme.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: disabled
                  ? AppTheme.textMuted
                  : (isActive ? effectiveColor : AppTheme.textSecondary),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: disabled
                    ? AppTheme.textMuted
                    : (isActive ? effectiveColor : AppTheme.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );

    if (tooltip == null) return child;
    return Tooltip(message: tooltip!, child: child);
  }
}

class _CompactTextField extends StatefulWidget {
  const _CompactTextField({
    required this.width,
    required this.controller,
    required this.enabled,
    required this.hintText,
    required this.onChanged,
    this.keyboardType,
    this.inputFormatters,
  });

  final double width;
  final TextEditingController controller;
  final bool enabled;
  final String hintText;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  @override
  State<_CompactTextField> createState() => _CompactTextFieldState();
}

class _CompactTextFieldState extends State<_CompactTextField> {
  final FocusNode _focusNode = FocusNode();
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    if (mounted && _hasFocus != _focusNode.hasFocus) {
      setState(() {
        _hasFocus = _focusNode.hasFocus;
      });
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.width,
      height: 32,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: _hasFocus ? AppTheme.accent : AppTheme.border,
          width: _hasFocus ? 1.5 : 1,
        ),
      ),
      child: TextField(
        focusNode: _focusNode,
        controller: widget.controller,
        enabled: widget.enabled,
        onChanged: widget.onChanged,
        keyboardType: widget.keyboardType,
        inputFormatters: widget.inputFormatters,
        maxLines: 1,
        style: TextStyle(
          color: widget.enabled ? AppTheme.textPrimary : AppTheme.textMuted,
          fontSize: 12,
          fontFamily: AppTheme.monoFontFamily,
        ),
        decoration: InputDecoration(
          isCollapsed: true,
          filled: false,
          hintText: widget.hintText,
          hintStyle: TextStyle(color: AppTheme.textMuted, fontSize: 12),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}
