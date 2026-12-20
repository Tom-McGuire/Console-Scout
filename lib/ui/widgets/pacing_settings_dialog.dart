import 'package:material_ui/material_ui.dart';

import '../../domain/models/pacing_config.dart';
import '../theme/app_theme.dart';

class PacingSettingsDialog extends StatefulWidget {
  const PacingSettingsDialog({
    super.key,
    required this.initialConfig,
    required this.onSave,
  });

  final PacingConfig initialConfig;
  final ValueChanged<PacingConfig> onSave;

  @override
  State<PacingSettingsDialog> createState() => _PacingSettingsDialogState();
}

class _PacingSettingsDialogState extends State<PacingSettingsDialog> {
  late PacingConfig _config;
  late final TextEditingController _promptRegexController;

  @override
  void initState() {
    super.initState();
    _config = widget.initialConfig;
    _promptRegexController = TextEditingController(text: _config.promptPattern);
  }

  @override
  void dispose() {
    _promptRegexController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'Character & Line Pacing',
        style: TextStyle(color: AppTheme.textPrimary, fontSize: 16),
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Inter-Character Delay (ms/char)',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: PacingConfig.interCharPresetsMs.map((ms) {
                  final selected = _config.interCharDelayMs == ms;
                  return ChoiceChip(
                    label: Text('${ms}ms', style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    onSelected: (_) {
                      setState(
                        () => _config = _config.copyWith(interCharDelayMs: ms),
                      );
                    },
                    selectedColor: AppTheme.accent.withValues(alpha: 0.2),
                    labelStyle: TextStyle(
                      color: selected ? AppTheme.accent : AppTheme.textPrimary,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                    side: BorderSide(
                      color: selected ? AppTheme.accent : AppTheme.border,
                    ),
                    backgroundColor: AppTheme.surfaceHigh,
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Inter-Line Delay',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${_config.interLineDelayMs} ms',
                    style: TextStyle(
                      color: AppTheme.accent,
                      fontSize: 12,
                      fontFamily: AppTheme.monoFontFamily,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _config.interLineDelayMs.toDouble().clamp(50, 2000),
                min: 50,
                max: 2000,
                divisions: 39,
                activeColor: AppTheme.accent,
                onChanged: (val) {
                  setState(() {
                    _config = _config.copyWith(interLineDelayMs: val.round());
                  });
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Line Ending',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<LineEnding>(
                initialValue: _config.lineEnding,
                dropdownColor: AppTheme.surfaceElevated,
                items: LineEnding.values
                    .map(
                      (e) => DropdownMenuItem(value: e, child: Text(e.label)),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _config = _config.copyWith(lineEnding: val));
                  }
                },
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Hex Escape Sequences',
                  style: TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                ),
                subtitle: Text(
                  r'Parse \xHH sequences (e.g. \x02PON\x03) before sending',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                ),
                value: _config.hexEscapeEnabled,
                activeThumbColor: AppTheme.accent,
                onChanged: (val) {
                  setState(
                    () => _config = _config.copyWith(hexEscapeEnabled: val),
                  );
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Wait for Prompt Between Lines',
                  style: TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                ),
                subtitle: Text(
                  'Pause multi-line paste until device echoes a prompt match',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                ),
                value: _config.waitForPrompt,
                activeThumbColor: AppTheme.accent,
                onChanged: (val) {
                  setState(
                    () => _config = _config.copyWith(waitForPrompt: val),
                  );
                },
              ),
              if (_config.waitForPrompt) ...[
                const SizedBox(height: 6),
                TextField(
                  controller: _promptRegexController,
                  style: TextStyle(
                    fontFamily: AppTheme.monoFontFamily,
                    fontSize: 12,
                    color: AppTheme.textPrimary,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Prompt Regex Pattern',
                    hintText: r'[#>$]\s*$',
                  ),
                  onChanged: (val) {
                    _config = _config.copyWith(promptPattern: val);
                  },
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Auto-Pager (--More--)',
                  style: TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                ),
                subtitle: Text(
                  'Automatically send Space when device pauses on --More--',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                ),
                value: _config.autoPagerEnabled,
                activeThumbColor: AppTheme.accent,
                onChanged: (val) {
                  setState(
                    () => _config = _config.copyWith(autoPagerEnabled: val),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            widget.onSave(
              _config.copyWith(promptPattern: _promptRegexController.text),
            );
            Navigator.of(context).pop();
          },
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.accent,
            foregroundColor: Colors.white,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
