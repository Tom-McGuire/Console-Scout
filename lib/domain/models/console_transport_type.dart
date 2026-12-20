enum ConsoleTransportType {
  serial('Serial'),
  tcp('TCP'),
  telnet('Telnet'),
  ssh('SSH'),
  demo('Demo');

  const ConsoleTransportType(this.label);

  final String label;

  bool get isNetwork =>
      this == ConsoleTransportType.tcp ||
      this == ConsoleTransportType.telnet ||
      this == ConsoleTransportType.ssh;
}
