enum SerialParity {
  none('N', 'None'),
  even('E', 'Even'),
  odd('O', 'Odd');

  const SerialParity(this.shortCode, this.label);

  final String shortCode;
  final String label;
}

enum SerialFlowControl {
  none('None'),
  rtsCts('RTS/CTS'),
  xonXoff('XON/XOFF');

  const SerialFlowControl(this.label);

  final String label;
}

class SerialConfig {
  const SerialConfig({
    this.baudRate = 9600,
    this.dataBits = 8,
    this.parity = SerialParity.none,
    this.stopBits = 1,
    this.flowControl = SerialFlowControl.none,
  });

  final int baudRate;
  final int dataBits;
  final SerialParity parity;
  final int stopBits;
  final SerialFlowControl flowControl;

  static const List<int> standardBaudRates = [
    1200,
    2400,
    4800,
    9600,
    19200,
    38400,
    57600,
    115200,
    230400,
  ];

  static const SerialConfig preset9600 = SerialConfig(baudRate: 9600);
  static const SerialConfig preset38400 = SerialConfig(baudRate: 38400);
  static const SerialConfig preset57600 = SerialConfig(baudRate: 57600);
  static const SerialConfig preset115200 = SerialConfig(baudRate: 115200);

  String get shortLabel => '$baudRate $dataBits${parity.shortCode}$stopBits';

  SerialConfig copyWith({
    int? baudRate,
    int? dataBits,
    SerialParity? parity,
    int? stopBits,
    SerialFlowControl? flowControl,
  }) {
    return SerialConfig(
      baudRate: baudRate ?? this.baudRate,
      dataBits: dataBits ?? this.dataBits,
      parity: parity ?? this.parity,
      stopBits: stopBits ?? this.stopBits,
      flowControl: flowControl ?? this.flowControl,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SerialConfig &&
        other.baudRate == baudRate &&
        other.dataBits == dataBits &&
        other.parity == parity &&
        other.stopBits == stopBits &&
        other.flowControl == flowControl;
  }

  @override
  int get hashCode =>
      Object.hash(baudRate, dataBits, parity, stopBits, flowControl);
}
