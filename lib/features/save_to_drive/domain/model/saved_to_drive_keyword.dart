import 'package:jmap_dart_client/jmap/core/error/method/error_method_response.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:tmail_ui_user/main/exceptions/remote/method_level_exception.dart';

final savedToDriveKeyword = KeyWordIdentifier('savedtodrive');

bool isSavedToDriveKeywordRefused(Object error) {
  final type = switch (error) {
    ErrorMethodResponse(:final type) => type,
    MethodLevelErrors(:final type) => type,
    _ => null,
  };
  return type != null &&
      type != ErrorMethodResponse.serverFail &&
      type != ErrorMethodResponse.serverUnavailable;
}
