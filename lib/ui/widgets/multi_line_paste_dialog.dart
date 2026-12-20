import 'package:material_ui/material_ui.dart';

import '../../domain/models/pacing_config.dart';
import '../theme/app_theme.dart';

class MultiLinePasteDialog extends StatefulWidget {
  const MultiLinePasteDialog({
    super.key,
    required this.pacingConfig,
    required this.isConnected,
    required this.onSendPaced,
  });

  final PacingConfig pacingConfig;
  final bool isConnected;
  final ValueChanged<String> onSendPaced;

  @override
  State<MultiLinePasteDialog> createState() => _MultiLinePasteDialogState();
}

class _MultiLinePasteDialogState extends State<MultiLinePasteDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int get _lineCount {
    final text = _controller.text;
    if (text.isEmpty) return 0;
    return text.split('\n').length;
  }

  @override
  Widget build(BuildContext context) {
    final lineCount = _lineCount;

    return AlertDialog(
      title: Text(
        'Multi-Line Paced Paste',
        style: TextStyle(color: AppTheme.textPrimary, fontSize: 16),
      ),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Paste switch/router configuration blocks below. Lines will be transmitted at ${widget.pacingConfig.interCharDelayMs}ms/char with ${widget.pacingConfig.interLineDelayMs}ms between lines.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 280,
              child: TextField(
                controller: _controller,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                onChanged: (_) => setState(() {}),
                style: TextStyle(
                  fontFamily: AppTheme.monoFontFamily,
                  fontSize: 12,
                  color: AppTheme.textPrimary,
                ),
                decoration: const InputDecoration(
                  hintText:
                      'configure terminal\ninterface GigabitEthernet0/1\n description Uplink\n no shutdown\nend',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$lineCount ${lineCount == 1 ? 'line' : 'lines'} • ${_controller.text.length} chars',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
                if (!widget.isConnected)
                  Text(
                    'Connect to a target to transmit',
                    style: TextStyle(color: AppTheme.warning, fontSize: 11),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: widget.isConnected && _controller.text.isNotEmpty
              ? () {
                  final text = _controller.text;
                  Navigator.of(context).pop();
                  widget.onSendPaced(text);
                }
              : null,
          icon: const Icon(Icons.playlist_play, size: 18),
          label: const Text('Send Paced'),
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.accent,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
