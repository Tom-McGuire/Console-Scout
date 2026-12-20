import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/pacing_config.dart';
import '../theme/app_theme.dart';

class BufferedInputBar extends StatefulWidget {
  const BufferedInputBar({
    super.key,
    required this.controller,
    required this.isConnected,
    required this.isLiveMode,
    required this.pacingConfig,
    required this.endpointLabel,
    required this.txBytes,
    required this.rxBytes,
    required this.onSendCommand,
    required this.onLiveKeystroke,
    required this.onHistoryPrevious,
    required this.onHistoryNext,
    required this.onToggleHexEscape,
    required this.onLineEndingChanged,
    required this.onOpenMultiLinePaste,
  });

  final TextEditingController controller;
  final bool isConnected;
  final bool isLiveMode;
  final PacingConfig pacingConfig;
  final String endpointLabel;
  final int txBytes;
  final int rxBytes;
  final VoidCallback onSendCommand;
  final ValueChanged<String> onLiveKeystroke;
  final VoidCallback onHistoryPrevious;
  final VoidCallback onHistoryNext;
  final VoidCallback onToggleHexEscape;
  final ValueChanged<LineEnding> onLineEndingChanged;
  final VoidCallback onOpenMultiLinePaste;

  @override
  State<BufferedInputBar> createState() => _BufferedInputBarState();
}

class _BufferedInputBarState extends State<BufferedInputBar> {
  final FocusNode _inputFocusNode = FocusNode();
  String _lastLiveText = '';

  @override
  void dispose() {
    _inputFocusNode.dispose();
    super.dispose();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (widget.isLiveMode) {
      if (event.logicalKey == LogicalKeyboardKey.enter) {
        widget.onLiveKeystroke('\r');
        widget.controller.clear();
        _lastLiveText = '';
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.backspace) {
        widget.onLiveKeystroke('\x08');
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.tab) {
        widget.onLiveKeystroke('\t');
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      widget.onHistoryPrevious();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      widget.onHistoryNext();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter &&
        !HardwareKeyboard.instance.isShiftPressed) {
      if (widget.isConnected) {
        widget.onSendCommand();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onChanged(String value) {
    if (!widget.isLiveMode || !widget.isConnected) return;
    if (value.length > _lastLiveText.length &&
        value.startsWith(_lastLiveText)) {
      final delta = value.substring(_lastLiveText.length);
      widget.onLiveKeystroke(delta);
    }
    widget.controller.clear();
    _lastLiveText = '';
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final modeText = widget.isLiveMode
        ? 'Live Keystroke'
        : 'Buffered (${widget.pacingConfig.interCharDelayMs}ms/char)';
    final statusLeft = widget.isConnected
        ? 'Connected: ${widget.endpointLabel}'
        : 'Disconnected';

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Row(
              children: [
                if (widget.isLiveMode) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.warning.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: AppTheme.warning.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Text(
                      'LIVE MODE',
                      style: TextStyle(
                        color: AppTheme.warning,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Focus(
                    onKeyEvent: _handleKeyEvent,
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _inputFocusNode,
                      onChanged: _onChanged,
                      style: TextStyle(
                        fontFamily: AppTheme.monoFontFamily,
                        fontSize: 13,
                        color: AppTheme.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: widget.isLiveMode
                            ? 'Live Keystroke Mode active — keystrokes transmit immediately...'
                            : 'Type command to buffer — press Enter to send character-by-character...',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: widget.onToggleHexEscape,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: widget.pacingConfig.hexEscapeEnabled
                          ? AppTheme.warning.withValues(alpha: 0.16)
                          : AppTheme.surfaceHigh,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: widget.pacingConfig.hexEscapeEnabled
                            ? AppTheme.warning
                            : AppTheme.border,
                      ),
                    ),
                    child: Text(
                      r'Hex (\x02)',
                      style: TextStyle(
                        fontFamily: AppTheme.monoFontFamily,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: widget.pacingConfig.hexEscapeEnabled
                            ? AppTheme.warning
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceHigh,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<LineEnding>(
                      value: widget.pacingConfig.lineEnding,
                      isDense: true,
                      dropdownColor: AppTheme.surfaceElevated,
                      style: TextStyle(
                        fontFamily: AppTheme.monoFontFamily,
                        color: AppTheme.textPrimary,
                        fontSize: 12,
                      ),
                      items: LineEnding.values
                          .map(
                            (e) => DropdownMenuItem(
                              value: e,
                              child: Text(e.shortLabel),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) widget.onLineEndingChanged(val);
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                OutlinedButton(
                  onPressed: widget.onOpenMultiLinePaste,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textPrimary,
                    side: BorderSide(color: AppTheme.border),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                  child: const Text(
                    'Multi-Line',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton.icon(
                  onPressed: widget.isConnected ? widget.onSendCommand : null,
                  icon: const Icon(Icons.send, size: 15),
                  label: const Text('Send', style: TextStyle(fontSize: 12)),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceHigh,
              border: Border(top: BorderSide(color: AppTheme.border)),
            ),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.isConnected
                        ? AppTheme.success
                        : AppTheme.textMuted,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '$statusLeft • TX: ${_formatBytes(widget.txBytes)} • RX: ${_formatBytes(widget.rxBytes)} • Mode: $modeText',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
