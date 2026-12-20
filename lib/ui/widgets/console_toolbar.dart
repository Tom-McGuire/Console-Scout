import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class ConsoleToolbar extends StatefulWidget {
  const ConsoleToolbar({
    super.key,
    this.toolbarKey,
    required this.isConnected,
    required this.onSendControlBytes,
    this.onSendBreak,
    required this.isHexView,
    required this.onToggleHexView,
    required this.showTimestamps,
    required this.onToggleTimestamps,
    required this.showDirectionTags,
    required this.onToggleDirectionTags,
    required this.autoPagerEnabled,
    required this.onToggleAutoPager,
    required this.searchQuery,
    required this.onSearchChanged,
  });

  final GlobalKey? toolbarKey;
  final bool isConnected;
  final void Function(List<int> bytes, String label) onSendControlBytes;
  final VoidCallback? onSendBreak;
  final bool isHexView;
  final ValueChanged<bool> onToggleHexView;
  final bool showTimestamps;
  final VoidCallback onToggleTimestamps;
  final bool showDirectionTags;
  final VoidCallback onToggleDirectionTags;
  final bool autoPagerEnabled;
  final VoidCallback onToggleAutoPager;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;

  @override
  State<ConsoleToolbar> createState() => _ConsoleToolbarState();
}

class _ConsoleToolbarState extends State<ConsoleToolbar> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.searchQuery);
  }

  @override
  void didUpdateWidget(covariant ConsoleToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != _searchController.text) {
      _searchController.text = widget.searchQuery;
      _searchController.selection = TextSelection.collapsed(
        offset: _searchController.text.length,
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: widget.toolbarKey,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceHigh,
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
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ControlKeyPill(
                        label: 'Ctrl+C',
                        enabled: widget.isConnected,
                        onPressed: () =>
                            widget.onSendControlBytes(const [0x03], 'Ctrl+C'),
                      ),
                      const SizedBox(width: 4),
                      _ControlKeyPill(
                        label: 'Ctrl+Z',
                        enabled: widget.isConnected,
                        onPressed: () =>
                            widget.onSendControlBytes(const [0x1A], 'Ctrl+Z'),
                      ),
                      const SizedBox(width: 4),
                      _ControlKeyPill(
                        label: 'ESC',
                        enabled: widget.isConnected,
                        onPressed: () =>
                            widget.onSendControlBytes(const [0x1B], 'ESC'),
                      ),
                      const SizedBox(width: 4),
                      _ControlKeyPill(
                        label: 'Tab',
                        enabled: widget.isConnected,
                        onPressed: () =>
                            widget.onSendControlBytes(const [0x09], 'Tab'),
                      ),
                      const SizedBox(width: 4),
                      _ControlKeyPill(
                        label: 'Space',
                        enabled: widget.isConnected,
                        onPressed: () =>
                            widget.onSendControlBytes(const [0x20], 'Space'),
                      ),
                      const SizedBox(width: 4),
                      _ControlKeyPill(
                        label: 'Break',
                        enabled: widget.isConnected,
                        onPressed: widget.onSendBreak ??
                            () => widget.onSendControlBytes(
                                  const [0x00],
                                  'Break',
                                ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _SegmentPill(
                              label: 'Text',
                              selected: !widget.isHexView,
                              onTap: () => widget.onToggleHexView(false),
                            ),
                            _SegmentPill(
                              label: 'Hex + ASCII',
                              selected: widget.isHexView,
                              onTap: () => widget.onToggleHexView(true),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _TogglePill(
                        label: 'Timestamps',
                        active: widget.showTimestamps,
                        onTap: widget.onToggleTimestamps,
                      ),
                      const SizedBox(width: 6),
                      _TogglePill(
                        label: 'TX/RX',
                        active: widget.showDirectionTags,
                        onTap: widget.onToggleDirectionTags,
                      ),
                      const SizedBox(width: 6),
                      _TogglePill(
                        label: 'Auto-Pager',
                        active: widget.autoPagerEnabled,
                        onTap: widget.onToggleAutoPager,
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 210,
                        height: 28,
                        child: TextField(
                          controller: _searchController,
                          onChanged: widget.onSearchChanged,
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 12,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Filter transcript...',
                            prefixIcon: Icon(
                              Icons.search,
                              size: 15,
                              color: AppTheme.textMuted,
                            ),
                            prefixIconConstraints: const BoxConstraints(
                              minWidth: 28,
                              minHeight: 28,
                            ),
                            suffixIcon: widget.searchQuery.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      _searchController.clear();
                                      widget.onSearchChanged('');
                                    },
                                    icon: Icon(
                                      Icons.close,
                                      size: 14,
                                      color: AppTheme.textSecondary,
                                    ),
                                    padding: EdgeInsets.zero,
                                  )
                                : null,
                            suffixIconConstraints: const BoxConstraints(
                              minWidth: 26,
                              minHeight: 26,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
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

class _ControlKeyPill extends StatelessWidget {
  const _ControlKeyPill({
    required this.label,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onPressed : null,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: enabled ? AppTheme.surface : AppTheme.surfaceHigh,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: enabled
                ? AppTheme.border
                : AppTheme.border.withValues(alpha: 0.4),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: AppTheme.monoFontFamily,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: enabled ? AppTheme.textPrimary : AppTheme.textMuted,
          ),
        ),
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.accent.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppTheme.accent : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _TogglePill extends StatelessWidget {
  const _TogglePill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active
              ? AppTheme.accent.withValues(alpha: 0.15)
              : AppTheme.surface,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: active ? AppTheme.accent : AppTheme.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? AppTheme.accent : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
