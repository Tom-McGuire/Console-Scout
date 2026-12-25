enum ConsoleTransportType {
  serial('Serial'),
  tcp('TCP'),
  udp('UDP'),
  osc('OSC'),
  telnet('Telnet'),
  ssh('SSH'),
  demo('Demo');

  const ConsoleTransportType(this.label);

  final String label;

  bool get isNetwork =>
      this == ConsoleTransportType.tcp ||
      this == ConsoleTransportType.udp ||
      this == ConsoleTransportType.osc ||
      this == ConsoleTransportType.telnet ||
      this == ConsoleTransportType.ssh;
}
