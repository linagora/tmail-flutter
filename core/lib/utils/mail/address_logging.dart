import 'package:core/utils/app_logger.dart';

/// Whether the validation of a mail address may write the address to the logs.
enum AddressLogging {
  enabled,
  disabled;

  void info(String message) {
    if (this == enabled) log(message);
  }

  void warning(String message) {
    if (this == enabled) logWarning(message);
  }
}
