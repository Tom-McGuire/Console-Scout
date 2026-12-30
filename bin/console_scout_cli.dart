import 'dart:io';

import 'package:console_scout/cli/console_scout_cli_runner.dart';

Future<void> main(List<String> args) async {
  final runner = ConsoleScoutCliRunner();
  runner.installSignalHandlers();
  try {
    exitCode = await runner.run(args);
  } finally {
    await runner.disposeSignalHandlers();
  }
}
