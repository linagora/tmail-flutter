import 'package:core/utils/logging/app_logger_registry.dart';
import 'package:core/utils/logging/log_handler.dart';
import 'package:core/utils/logging/log_record.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keeps every record logged while the current test runs.
class CapturingLogger extends LogHandler {
  CapturingLogger.register() {
    AppLoggerRegistry.instance.registerHandler(this);
    addTearDown(AppLoggerRegistry.instance.resetForTesting);
  }

  final records = <LogRecord>[];

  String get messages => records.map((record) => record.rawMessage).join('\n');

  @override
  void handle(LogRecord record) => records.add(record);
}
