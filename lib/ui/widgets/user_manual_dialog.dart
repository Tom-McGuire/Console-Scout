import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';

class UserManualDialog extends StatelessWidget {
  const UserManualDialog({super.key});

  static final Uri _userManualUri = Uri.parse(
    'https://github.com/Tom-McGuire/Console-Scout/blob/main/USER_MANUAL.pdf',
  );

  Future<void> _openFullManual(BuildContext context) async {
    final ok = await launchUrl(
      _userManualUri,
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open $_userManualUri in browser.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.menu_book_outlined, color: AppTheme.accent, size: 20),
          const SizedBox(width: 8),
          Text(
            'Console Scout Quick Reference',
            style: TextStyle(color: AppTheme.textPrimary, fontSize: 16),
          ),
        ],
      ),
      content: SizedBox(
        width: 540,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              _ManualSection(
                title: '1. Buffered Mode vs. Live Keystroke Mode',
                body:
                    'Buffered Mode (default) lets you compose and edit full commands locally with ↑/↓ history before pressing Enter. Live Mode transmits each keystroke immediately for interactive prompts, BIOS menus, or pagination.',
              ),
              _ManualSection(
                title: '2. Character & Line Pacing',
                body:
                    'Legacy UARTs and switch consoles can drop characters during fast pastes. Console Scout paces every character (default 10ms/char) and pauses between lines (default 150ms) so multi-line configs apply cleanly without buffer overruns.',
              ),
              _ManualSection(
                title: r'3. Hex Escape Sequences (\x02PON\x03)',
                body:
                    r'Enable the Hex (\x02) pill in the input bar to embed raw byte escapes such as \x02 (STX), \x03 (ETX), \x1B (ESC), or \x0D (CR) directly inside ASCII commands.',
              ),
              _ManualSection(
                title: '4. Raw Control Keys',
                body:
                    'Use the toolbar pills (Ctrl+C, Ctrl+Z, ESC, Tab, Space, Break) to send non-printable control bytes immediately, even while Buffered Mode is active.',
              ),
              _ManualSection(
                title: '5. Linux Serial Port Permissions (dialout)',
                body:
                    'If opening /dev/ttyUSB0 or /dev/ttyACM0 fails with Permission Denied on Linux, add your user to the dialout group and re-login:\n  sudo usermod -aG dialout \$USER',
                isLast: true,
              ),
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton.icon(
          onPressed: () => _openFullManual(context),
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
          label: const Text('Open Full PDF Manual'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.accent,
            side: BorderSide(color: AppTheme.accent),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.accent,
            foregroundColor: Colors.white,
          ),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _ManualSection extends StatelessWidget {
  const _ManualSection({
    required this.title,
    required this.body,
    this.isLast = false,
  });

  final String title;
  final String body;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.surfaceHigh,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: AppTheme.accent,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            SelectableText(
              body,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
