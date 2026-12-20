class SerialPortInfo {
  const SerialPortInfo({
    required this.portName,
    this.description = '',
    this.chipset = '',
    this.vendorId = '',
    this.productId = '',
  });

  final String portName;
  final String description;
  final String chipset;
  final String vendorId;
  final String productId;

  String get displayLabel {
    final detail = chipset.isNotEmpty ? chipset : description;
    if (detail.isEmpty) return portName;
    return '$portName — $detail';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SerialPortInfo &&
        other.portName == portName &&
        other.description == description &&
        other.chipset == chipset &&
        other.vendorId == vendorId &&
        other.productId == productId;
  }

  @override
  int get hashCode =>
      Object.hash(portName, description, chipset, vendorId, productId);
}
