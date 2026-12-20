import 'package:material_ui/material_ui.dart';

import '../../domain/models/console_macro.dart';
import '../theme/app_theme.dart';

class MacroSidebar extends StatelessWidget {
  const MacroSidebar({
    super.key,
    required this.macros,
    required this.isConnected,
    required this.onStageMacro,
    required this.onSendMacro,
    required this.onDeleteMacro,
    required this.onAddMacro,
    required this.onImportMacros,
    required this.onExportMacros,
  });

  final List<ConsoleMacro> macros;
  final bool isConnected;
  final ValueChanged<ConsoleMacro> onStageMacro;
  final ValueChanged<ConsoleMacro> onSendMacro;
  final ValueChanged<ConsoleMacro> onDeleteMacro;
  final VoidCallback onAddMacro;
  final VoidCallback onImportMacros;
  final VoidCallback onExportMacros;

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<ConsoleMacro>>{};
    for (final macro in macros) {
      grouped.putIfAbsent(macro.group, () => []).add(macro);
    }

    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(left: BorderSide(color: AppTheme.border)),
      ),
      child: Column(
        children: [
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AppTheme.surfaceHigh,
              border: Border(bottom: BorderSide(color: AppTheme.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'MACROS & SNIPPETS',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onAddMacro,
                  icon: const Icon(Icons.add, size: 15),
                  label: const Text('Add', style: TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onSelected: (value) {
                    if (value == 'import') {
                      onImportMacros();
                    } else if (value == 'export') {
                      onExportMacros();
                    }
                  },
                  icon: Icon(
                    Icons.more_vert,
                    size: 17,
                    color: AppTheme.textSecondary,
                  ),
                  tooltip: 'Import / Export Macros',
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'import',
                      child: Text('Import Macros (.json)'),
                    ),
                    PopupMenuItem(
                      value: 'export',
                      child: Text('Export Macros (.json)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: macros.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'No macros saved yet.\nClick + Add to create a reusable snippet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(8),
                    children: grouped.entries.map((entry) {
                      return ExpansionTile(
                        initiallyExpanded: true,
                        tilePadding: const EdgeInsets.symmetric(horizontal: 6),
                        childrenPadding: const EdgeInsets.only(bottom: 6),
                        shape: const Border(),
                        collapsedShape: const Border(),
                        title: Text(
                          '${entry.key} (${entry.value.length})',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        children: entry.value
                            .map((macro) => _MacroCard(
                                  macro: macro,
                                  isConnected: isConnected,
                                  onStage: () => onStageMacro(macro),
                                  onSend: () => onSendMacro(macro),
                                  onDelete: () => onDeleteMacro(macro),
                                ))
                            .toList(),
                      );
                    }).toList(),
                  ),
          ),
        ],
      ),
    );
  }
}

class _MacroCard extends StatelessWidget {
  const _MacroCard({
    required this.macro,
    required this.isConnected,
    required this.onStage,
    required this.onSend,
    required this.onDelete,
  });

  final ConsoleMacro macro;
  final bool isConnected;
  final VoidCallback onStage;
  final VoidCallback onSend;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: AppTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  macro.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (macro.hexEscape) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.warning.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    'HEX',
                    style: TextStyle(
                      color: AppTheme.warning,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 2),
              InkWell(
                onTap: onDelete,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.delete_outline,
                    size: 14,
                    color: AppTheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            macro.command,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTheme.monoFontFamily,
              fontSize: 11,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onStage,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.textPrimary,
                    side: BorderSide(color: AppTheme.border),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                  ),
                  child: const Text('Stage', style: TextStyle(fontSize: 11)),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: FilledButton(
                  onPressed: isConnected ? onSend : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                  ),
                  child: const Text('Send', style: TextStyle(fontSize: 11)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
