import 'package:console_scout/data/services/macro_repository.dart';
import 'package:console_scout/data/services/transports/serial_port_discovery.dart';
import 'package:console_scout/domain/models/console_macro.dart';
import 'package:console_scout/domain/models/console_transport_type.dart';
import 'package:console_scout/domain/models/launch_adapter_config.dart';
import 'package:console_scout/domain/models/network_adapter_option.dart';
import 'package:console_scout/domain/models/serial_port_info.dart';
import 'package:console_scout/ui/features/main/main_view_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyPortDiscovery extends SerialPortDiscovery {
  @override
  Future<List<SerialPortInfo>> discoverPorts() async => const [];
}

class _InMemoryMacroRepo extends MacroRepository {
  @override
  Future<List<ConsoleMacro>> loadMacros() async => const [];

  @override
  Future<void> saveMacros(List<ConsoleMacro> macros) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => '/tmp/console_scout_adapter_test',
    );
  });

  group('LaunchAdapterConfig.fromArgs', () {
    test('parses space-separated and equals flags and ignores unknown flags', () {
      final spaceParsed = LaunchAdapterConfig.fromArgs([
        '--foo',
        'bar',
        '--adapter-ip',
        '192.168.10.5',
        '--adapter-name',
        'eth0',
        '--unknown',
      ]);
      expect(spaceParsed.hasAdapterOverride, isTrue);
      expect(spaceParsed.adapterIp, '192.168.10.5');
      expect(spaceParsed.adapterName, 'eth0');

      final eqParsed = LaunchAdapterConfig.fromArgs([
        '--adapter-ip=10.0.0.42',
        '--adapter-name=enp3s0',
      ]);
      expect(eqParsed.hasAdapterOverride, isTrue);
      expect(eqParsed.adapterIp, '10.0.0.42');
      expect(eqParsed.adapterName, 'enp3s0');

      final empty = LaunchAdapterConfig.fromArgs(['--unrelated', '123']);
      expect(empty.hasAdapterOverride, isFalse);
      expect(empty.adapterIp, isNull);
      expect(empty.adapterName, isNull);
    });
  });

  group('LaunchAdapterConfig.matchAdapter', () {
    const adapters = [
      NetworkAdapterOption(name: 'eth0', ipAddress: '192.168.1.50'),
      NetworkAdapterOption(name: 'AV-VLAN20', ipAddress: '10.101.20.5'),
      NetworkAdapterOption(name: 'Wi-Fi USB', ipAddress: '172.16.0.12'),
    ];

    test('prioritizes exact IPv4 match over name match', () {
      const cfg = LaunchAdapterConfig(
        adapterIp: '10.101.20.5',
        adapterName: 'eth0',
      );
      expect(cfg.matchAdapter(adapters), adapters[1]);
    });

    test('falls back to case-insensitive exact name match', () {
      const cfg = LaunchAdapterConfig(
        adapterIp: '192.0.2.99',
        adapterName: 'av-vlan20',
      );
      expect(cfg.matchAdapter(adapters), adapters[1]);
    });

    test('falls back to case-insensitive substring name match', () {
      const cfg = LaunchAdapterConfig(adapterName: 'wi-fi');
      expect(cfg.matchAdapter(adapters), adapters[2]);
    });

    test('returns null when neither IP nor name matches', () {
      const cfg = LaunchAdapterConfig(
        adapterIp: '192.0.2.99',
        adapterName: 'nonexistent',
      );
      expect(cfg.matchAdapter(adapters), isNull);
    });
  });

  group('MainViewModel adapter pre-selection', () {
    test('applies CLI override once on startup and preserves manual override across refresh', () async {
      const eth0 = NetworkAdapterOption(name: 'eth0', ipAddress: '192.168.1.50');
      const vlan20 = NetworkAdapterOption(name: 'vlan20', ipAddress: '10.101.20.5');

      final vm = MainViewModel(
        portDiscovery: _EmptyPortDiscovery(),
        macroRepository: _InMemoryMacroRepo(),
        initialAdapterConfig: const LaunchAdapterConfig(
          adapterIp: '10.101.20.5',
          adapterName: 'vlan20',
        ),
        adapterDiscovery: () async => const [eth0, vlan20],
      );
      addTearDown(vm.dispose);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(vm.selectedAdapter, vlan20);

      vm.setTransportType(ConsoleTransportType.udp);
      expect(vm.endpointLabel, contains('via vlan20'));

      // User manually overrides to eth0; subsequent refresh must NOT reset to vlan20.
      vm.selectNetworkAdapter(eth0);
      await vm.refreshNetworkAdapters();
      expect(vm.selectedAdapter, eth0);
      expect(vm.endpointLabel, contains('via eth0'));

      // User manually clears to Auto (OS Route) (null); refresh preserves null.
      vm.selectNetworkAdapter(null);
      await vm.refreshNetworkAdapters();
      expect(vm.selectedAdapter, isNull);
      expect(vm.endpointLabel, isNot(contains(' via ')));
    });
  });
}
