import 'network_adapter_option.dart';

class LaunchAdapterConfig {
  const LaunchAdapterConfig({
    this.adapterIp,
    this.adapterName,
  });

  final String? adapterIp;
  final String? adapterName;

  bool get hasAdapterOverride =>
      (adapterIp != null && adapterIp!.isNotEmpty) ||
      (adapterName != null && adapterName!.isNotEmpty);

  factory LaunchAdapterConfig.fromArgs(List<String> args) {
    String? ip;
    String? name;
    for (var i = 0; i < args.length; i++) {
      final arg = args[i];
      if (arg == '--adapter-ip' && i + 1 < args.length) {
        ip = args[i + 1].trim();
        i++;
      } else if (arg.startsWith('--adapter-ip=')) {
        ip = arg.substring('--adapter-ip='.length).trim();
      } else if (arg == '--adapter-name' && i + 1 < args.length) {
        name = args[i + 1].trim();
        i++;
      } else if (arg.startsWith('--adapter-name=')) {
        name = arg.substring('--adapter-name='.length).trim();
      }
    }
    return LaunchAdapterConfig(adapterIp: ip, adapterName: name);
  }

  /// Matches an adapter using the suite priority order:
  /// 1. Exact IPv4 match on [adapterIp]
  /// 2. Case-insensitive exact match on [adapterName]
  /// 3. Case-insensitive substring match on [adapterName]
  /// 4. `null` fallback
  NetworkAdapterOption? matchAdapter(List<NetworkAdapterOption> adapters) {
    if (adapters.isEmpty) return null;

    final ip = adapterIp?.trim();
    if (ip != null && ip.isNotEmpty) {
      for (final adapter in adapters) {
        if (adapter.ipAddress == ip) return adapter;
      }
    }

    final name = adapterName?.trim().toLowerCase();
    if (name != null && name.isNotEmpty) {
      for (final adapter in adapters) {
        if (adapter.name.toLowerCase() == name) return adapter;
      }
      for (final adapter in adapters) {
        if (adapter.name.toLowerCase().contains(name)) return adapter;
      }
    }

    return null;
  }
}
