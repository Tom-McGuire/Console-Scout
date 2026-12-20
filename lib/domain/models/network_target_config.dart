class NetworkTargetConfig {
  const NetworkTargetConfig({
    this.host = '192.168.1.1',
    this.port = 23,
    this.username = '',
    this.password = '',
  });

  final String host;
  final int port;
  final String username;
  final String password;

  String get displayEndpoint => '$host:$port';

  NetworkTargetConfig copyWith({
    String? host,
    int? port,
    String? username,
    String? password,
  }) {
    return NetworkTargetConfig(
      host: host ?? this.host,
      port: port ?? this.port,
      username: username ?? this.username,
      password: password ?? this.password,
    );
  }
}
