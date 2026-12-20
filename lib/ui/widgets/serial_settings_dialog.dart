import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/console_transport_type.dart';
import '../../domain/models/network_target_config.dart';
import '../../domain/models/serial_config.dart';
import '../theme/app_theme.dart';

class SerialSettingsDialog extends StatefulWidget {
  const SerialSettingsDialog({
    super.key,
    required this.transportType,
    required this.initialSerialConfig,
    required this.initialNetworkConfig,
    required this.onSave,
  });

  final ConsoleTransportType transportType;
  final SerialConfig initialSerialConfig;
  final NetworkTargetConfig initialNetworkConfig;
  final void Function(
    SerialConfig serialConfig,
    NetworkTargetConfig networkConfig,
  ) onSave;

  @override
  State<SerialSettingsDialog> createState() => _SerialSettingsDialogState();
}

class _SerialSettingsDialogState extends State<SerialSettingsDialog> {
  late SerialConfig _serial;
  late final TextEditingController _customBaudController;
  late final TextEditingController _sshUserController;
  late final TextEditingController _sshPassController;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _serial = widget.initialSerialConfig;
    _customBaudController = TextEditingController(
      text: _serial.baudRate.toString(),
    );
    _sshUserController = TextEditingController(
      text: widget.initialNetworkConfig.username,
    );
    _sshPassController = TextEditingController(
      text: widget.initialNetworkConfig.password,
    );
  }

  @override
  void dispose() {
    _customBaudController.dispose();
    _sshUserController.dispose();
    _sshPassController.dispose();
    super.dispose();
  }

  void _applyPreset(SerialConfig preset) {
    setState(() {
      _serial = preset;
      _customBaudController.text = preset.baudRate.toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSsh = widget.transportType == ConsoleTransportType.ssh;

    return AlertDialog(
      title: Text(
        isSsh ? 'SSH & Serial Port Settings' : 'Serial Port Settings',
        style: TextStyle(color: AppTheme.textPrimary, fontSize: 16),
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quick Presets',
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
                children: [
                  _PresetChip(
                    label: '9600 8N1',
                    selected: _serial == SerialConfig.preset9600,
                    onTap: () => _applyPreset(SerialConfig.preset9600),
                  ),
                  _PresetChip(
                    label: '38400 8N1',
                    selected: _serial == SerialConfig.preset38400,
                    onTap: () => _applyPreset(SerialConfig.preset38400),
                  ),
                  _PresetChip(
                    label: '57600 8N1',
                    selected: _serial == SerialConfig.preset57600,
                    onTap: () => _applyPreset(SerialConfig.preset57600),
                  ),
                  _PresetChip(
                    label: '115200 8N1',
                    selected: _serial == SerialConfig.preset115200,
                    onTap: () => _applyPreset(SerialConfig.preset115200),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Baud Rate',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<int>(
                          initialValue: SerialConfig.standardBaudRates
                                  .contains(_serial.baudRate)
                              ? _serial.baudRate
                              : null,
                          dropdownColor: AppTheme.surfaceElevated,
                          items: SerialConfig.standardBaudRates
                              .map(
                                (b) => DropdownMenuItem(
                                  value: b,
                                  child: Text('$b bps'),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _serial = _serial.copyWith(baudRate: val);
                                _customBaudController.text = val.toString();
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Custom Baud',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _customBaudController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          onChanged: (val) {
                            final parsed = int.tryParse(val);
                            if (parsed != null && parsed > 0) {
                              setState(() {
                                _serial = _serial.copyWith(baudRate: parsed);
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Data Bits',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<int>(
                          initialValue: _serial.dataBits,
                          dropdownColor: AppTheme.surfaceElevated,
                          items: const [
                            DropdownMenuItem(value: 7, child: Text('7 bits')),
                            DropdownMenuItem(value: 8, child: Text('8 bits')),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setState(
                                () => _serial = _serial.copyWith(dataBits: val),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Parity',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<SerialParity>(
                          initialValue: _serial.parity,
                          dropdownColor: AppTheme.surfaceElevated,
                          items: SerialParity.values
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p,
                                  child: Text(p.label),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(
                                () => _serial = _serial.copyWith(parity: val),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Stop Bits',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<int>(
                          initialValue: _serial.stopBits,
                          dropdownColor: AppTheme.surfaceElevated,
                          items: const [
                            DropdownMenuItem(value: 1, child: Text('1 bit')),
                            DropdownMenuItem(value: 2, child: Text('2 bits')),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setState(
                                () => _serial = _serial.copyWith(stopBits: val),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Flow Control',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<SerialFlowControl>(
                          initialValue: _serial.flowControl,
                          dropdownColor: AppTheme.surfaceElevated,
                          items: SerialFlowControl.values
                              .map(
                                (f) => DropdownMenuItem(
                                  value: f,
                                  child: Text(f.label),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(
                                () => _serial = _serial.copyWith(
                                  flowControl: val,
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (isSsh) ...[
                const SizedBox(height: 18),
                Divider(color: AppTheme.border),
                const SizedBox(height: 14),
                Text(
                  'SSH Authentication',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _sshUserController,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    hintText: 'admin',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _sshPassController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ],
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
            final updatedNet = widget.initialNetworkConfig.copyWith(
              username: _sshUserController.text.trim(),
              password: _sshPassController.text,
            );
            widget.onSave(_serial, updatedNet);
            Navigator.of(context).pop();
          },
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.accent,
            foregroundColor: Colors.white,
          ),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.accent.withValues(alpha: 0.2),
      labelStyle: TextStyle(
        color: selected ? AppTheme.accent : AppTheme.textPrimary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      ),
      side: BorderSide(color: selected ? AppTheme.accent : AppTheme.border),
      backgroundColor: AppTheme.surfaceHigh,
    );
  }
}
