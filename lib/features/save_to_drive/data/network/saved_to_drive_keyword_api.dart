import 'package:jmap_dart_client/http/http_client.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/jmap_request.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/set/set_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/set/set_email_response.dart';
import 'package:model/extensions/keyword_identifier_extension.dart';
import 'package:tmail_ui_user/features/base/mixin/handle_error_mixin.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';
import 'package:tmail_ui_user/main/error/capability_validator.dart';

class SavedToDriveKeywordApi with HandleSetErrorMixin {
  final HttpClient _httpClient;

  SavedToDriveKeywordApi(this._httpClient);

  Future<void> markSavedToDrive(
    Session session,
    AccountId accountId,
    EmailId emailId,
  ) async {
    final method = SetEmailMethod(accountId)
      ..addUpdates({emailId.id: savedToDriveKeyword.generateLabelActionPath()});

    final builder = JmapRequestBuilder(_httpClient, ProcessingInvocation());
    final invocation = builder.invocation(method);

    final capabilities = method.requiredCapabilities
        .toCapabilitiesSupportTeamMailboxes(session, accountId);
    final result = await (builder..usings(capabilities)).build().execute();

    final response = result.parse<SetEmailResponse>(
      invocation.methodCallId,
      SetEmailResponse.deserialize,
    );

    if (response?.updated?.containsKey(emailId.id) != true) {
      throw parseErrorForSetResponse(response, emailId.id);
    }
  }
}
