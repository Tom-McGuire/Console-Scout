import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/pacing_progress.dart';
import '../theme/app_theme.dart';

class StatusPacingBanner extends StatelessWidget {
  const StatusPacingBanner({
    super.key,
    required this.lastError,
    required this.onDismissError,
    required this.pacingProgress,
    required this.onTogglePausePacing,
    required this.onAbortPacing,
  });

  final String? lastError;
  final VoidCallback onDismissError;
  final PacingProgress pacingProgress;
  final VoidCallback onTogglePausePacing;
  final VoidCallback onAbortPacing;

  bool _hasDialoutHint(String error) {
    final lower = error.toLowerCase();
    return lower.contains('usermod') ||
        lower.contains('dialout') ||
        lower.contains('sudo');
  }

  Future<void> _copyFixCommand(BuildContext context) async {
    await Clipboard.setData(
      const ClipboardData(text: 'sudo usermod -aG dialout \$USER'),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Copied: sudo usermod -aG dialout \$USER'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (lastError == null && !pacingProgress.isRunning) {
      return const SizedBox.shrink();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (lastError != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.error.withValues(alpha: 0.12),
              border: Border(
                bottom: BorderSide(
                  color: AppTheme.error.withValues(alpha: 0.4),
                ),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.error_outline, color: AppTheme.error, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: SelectableText(
                    lastError!,
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (_hasDialoutHint(lastError!)) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => _copyFixCommand(context),
                    icon: const Icon(Icons.copy, size: 14),
                    label: const Text(
                      'Copy Fix Command',
                      style: TextStyle(fontSize: 12),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.error,
                      side: BorderSide(
                        color: AppTheme.error.withValues(alpha: 0.6),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                IconButton(
                  onPressed: onDismissError,
                  icon: Icon(
                    Icons.close,
                    size: 16,
                    color: AppTheme.textSecondary,
                  ),
                  tooltip: 'Dismiss',
                ),
              ],
            ),
          ),
        if (pacingProgress.isRunning)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.accent.withValues(alpha: 0.10),
              border: Border(
                bottom: BorderSide(
                  color: AppTheme.accent.withValues(alpha: 0.35),
                ),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  pacingProgress.isPaused
                      ? Icons.pause_circle_outline
                      : Icons.speed,
                  color: AppTheme.accent,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Text(
                  pacingProgress.totalLines > 1
                      ? 'Sending line ${pacingProgress.currentLine} of ${pacingProgress.totalLines}...'
                      : 'Sending ${pacingProgress.currentByte} of ${pacingProgress.totalBytes} bytes...',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pacingProgress.fraction,
                      minHeight: 6,
                      color: AppTheme.accent,
                      backgroundColor: AppTheme.surfaceElevated,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: onTogglePausePacing,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.accent,
                    side: BorderSide(
                      color: AppTheme.accent.withValues(alpha: 0.5),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                  child: Text(
                    pacingProgress.isPaused ? 'Resume' : 'Pause',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: onAbortPacing,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.error,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                  child: const Text('Abort', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
