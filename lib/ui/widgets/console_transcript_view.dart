import 'package:material_ui/material_ui.dart';

import '../../data/services/ansi_parser.dart';
import '../../data/services/hex_dump_formatter.dart';
import '../../domain/models/console_entry.dart';
import '../theme/app_theme.dart';

class ConsoleTranscriptView extends StatefulWidget {
  const ConsoleTranscriptView({
    super.key,
    required this.entries,
    required this.isHexView,
    required this.showTimestamps,
    required this.showDirectionTags,
    required this.autoScroll,
    required this.onAutoScrollChanged,
    required this.searchQuery,
    required this.onStartDemo,
  });

  final List<ConsoleEntry> entries;
  final bool isHexView;
  final bool showTimestamps;
  final bool showDirectionTags;
  final bool autoScroll;
  final ValueChanged<bool> onAutoScrollChanged;
  final String searchQuery;
  final VoidCallback onStartDemo;

  @override
  State<ConsoleTranscriptView> createState() => _ConsoleTranscriptViewState();
}

class _ConsoleTranscriptViewState extends State<ConsoleTranscriptView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void didUpdateWidget(covariant ConsoleTranscriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.autoScroll &&
        widget.entries.length != oldWidget.entries.length &&
        widget.entries.isNotEmpty) {
      _scrollToBottom();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  String _formatTimestamp(DateTime ts) {
    String two(int n) => n.toString().padLeft(2, '0');
    String three(int n) => n.toString().padLeft(3, '0');
    return '${two(ts.hour)}:${two(ts.minute)}:${two(ts.second)}.${three(ts.millisecond)}';
  }

  Color _directionColor(ConsoleDirection dir) {
    switch (dir) {
      case ConsoleDirection.rx:
        return AppTheme.success;
      case ConsoleDirection.tx:
        return AppTheme.accent;
      case ConsoleDirection.system:
        return AppTheme.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.entries.isEmpty) {
      return Container(
        color: AppTheme.scaffoldBg,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.terminal, color: AppTheme.accent, size: 26),
              ),
              const SizedBox(height: 14),
              Text(
                'Ready for Serial or Network Console',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select a USB-to-Serial adapter, TCP, Telnet, or SSH endpoint above and click Connect — or launch the interactive demo console to explore buffered pacing.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: widget.onStartDemo,
                icon: const Icon(Icons.play_circle_outline, size: 18),
                label: const Text('Launch Demo Console'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final query = widget.searchQuery.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.entries
        : widget.entries
            .where((e) => e.text.toLowerCase().contains(query))
            .toList();

    return Container(
      color: AppTheme.scaffoldBg,
      child: Stack(
        children: [
          ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final entry = filtered[index];
              if (widget.isHexView) {
                return _buildHexEntry(entry);
              }
              return _buildTextEntry(entry, query);
            },
          ),
          Positioned(
            right: 14,
            bottom: 12,
            child: InkWell(
              onTap: () {
                final next = !widget.autoScroll;
                widget.onAutoScrollChanged(next);
                if (next) _scrollToBottom();
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color:
                        widget.autoScroll ? AppTheme.accent : AppTheme.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      widget.autoScroll
                          ? Icons.vertical_align_bottom
                          : Icons.pause,
                      size: 14,
                      color: widget.autoScroll
                          ? AppTheme.accent
                          : AppTheme.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      widget.autoScroll ? 'Auto-scroll' : 'Scroll Paused',
                      style: TextStyle(
                        color: widget.autoScroll
                            ? AppTheme.accent
                            : AppTheme.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextEntry(ConsoleEntry entry, String query) {
    final dirColor = _directionColor(entry.direction);
    final segments = AnsiParser.parse(entry.text);

    final baseStyle = TextStyle(
      fontFamily: AppTheme.monoFontFamily,
      fontSize: 13,
      height: 1.4,
      color: entry.direction == ConsoleDirection.system
          ? AppTheme.textSecondary
          : AppTheme.textPrimary,
    );

    final spans = <InlineSpan>[];
    for (final seg in segments) {
      final segStyle = baseStyle.copyWith(
        color: _ansiColor(seg.fgColorIndex) ?? baseStyle.color,
        backgroundColor: _ansiColor(seg.bgColorIndex),
        fontWeight: seg.bold ? FontWeight.w700 : FontWeight.w400,
        decoration: seg.underline ? TextDecoration.underline : null,
      );
      if (query.isEmpty) {
        spans.add(TextSpan(text: seg.text, style: segStyle));
      } else {
        spans.addAll(_highlightMatches(seg.text, query, segStyle));
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showTimestamps) ...[
            Text(
              _formatTimestamp(entry.timestamp),
              style: TextStyle(
                fontFamily: AppTheme.monoFontFamily,
                fontSize: 11,
                height: 1.6,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (widget.showDirectionTags) ...[
            Container(
              margin: const EdgeInsets.only(top: 2),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: dirColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                entry.direction.tag,
                style: TextStyle(
                  fontFamily: AppTheme.monoFontFamily,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: dirColor,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: SelectableText.rich(
              TextSpan(children: spans),
            ),
          ),
        ],
      ),
    );
  }

  List<InlineSpan> _highlightMatches(
    String text,
    String query,
    TextStyle baseStyle,
  ) {
    final lower = text.toLowerCase();
    final spans = <InlineSpan>[];
    int start = 0;

    while (true) {
      final idx = lower.indexOf(query, start);
      if (idx == -1) {
        if (start < text.length) {
          spans.add(TextSpan(text: text.substring(start), style: baseStyle));
        }
        break;
      }
      if (idx > start) {
        spans.add(TextSpan(text: text.substring(start, idx), style: baseStyle));
      }
      spans.add(
        TextSpan(
          text: text.substring(idx, idx + query.length),
          style: baseStyle.copyWith(
            backgroundColor: AppTheme.warning.withValues(alpha: 0.35),
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      start = idx + query.length;
    }

    return spans;
  }

  Widget _buildHexEntry(ConsoleEntry entry) {
    final dirColor = _directionColor(entry.direction);
    final dump = HexDumpFormatter.format(entry.rawBytes);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (widget.showTimestamps) ...[
                Text(
                  _formatTimestamp(entry.timestamp),
                  style: TextStyle(
                    fontFamily: AppTheme.monoFontFamily,
                    fontSize: 11,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (widget.showDirectionTags) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: dirColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    entry.direction.tag,
                    style: TextStyle(
                      fontFamily: AppTheme.monoFontFamily,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: dirColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                '${entry.rawBytes.length} bytes',
                style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            dump.isEmpty
                ? '<empty>'
                : dump.map((r) => r.formattedLine).join('\n'),
            style: TextStyle(
              fontFamily: AppTheme.monoFontFamily,
              fontSize: 12,
              height: 1.45,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Color? _ansiColor(int? index) {
    if (index == null) return null;
    const palette = <int, Color>{
      30: Color(0xFF4B5563),
      31: Color(0xFFEF4444),
      32: Color(0xFF10B981),
      33: Color(0xFFF59E0B),
      34: Color(0xFF3B82F6),
      35: Color(0xFFA855F7),
      36: Color(0xFF06B6D4),
      37: Color(0xFFE5E7EB),
      90: Color(0xFF6B7280),
      91: Color(0xFFF87171),
      92: Color(0xFF34D399),
      93: Color(0xFFFBBF24),
      94: Color(0xFF60A5FA),
      95: Color(0xFFC084FC),
      96: Color(0xFF22D3EE),
      97: Color(0xFFFFFFFF),
    };
    return palette[index];
  }
}
