import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/patch_object.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/get/get_email_response.dart';
import 'package:jmap_dart_client/jmap/mail/email/set/set_email_method.dart';
import 'package:jmap_dart_client/jmap/mail/email/set/set_email_response.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';

import '../wait_for_condition.dart';
import 'jmap_test_client.dart';

/// Reads and clears the `savedtodrive` keyword straight on the JMAP server.
class JmapSavedKeyword {
  Future<void> waitUntilSet(EmailId emailId) async {
    final client = await JmapTestClient.current();
    await waitForCondition(
      () async {
        final response = await client.execute(
          GetEmailMethod(client.accountId)
            ..addIds({emailId.id})
            ..addProperties(Properties({'id', 'keywords'})),
          GetEmailResponse.deserialize,
        );
        return response.list.single.keywords?[savedToDriveKeyword] == true;
      },
      reason: 'Expected JMAP to store the savedtodrive keyword',
    );
  }

  /// Leaves the email as if the keyword write had never happened.
  Future<void> remove(EmailId emailId) async {
    final client = await JmapTestClient.current();
    final updates = {
      emailId.id: PatchObject({'keywords/${savedToDriveKeyword.value}': null}),
    };
    final response = await client.execute(
      SetEmailMethod(client.accountId)..addUpdates(updates),
      SetEmailResponse.deserialize,
    );
    if (!(response.updated?.keys.toSet() ?? <Id>{}).contains(emailId.id)) {
      throw StateError('savedtodrive keyword not removed: ${response.notUpdated}');
    }
  }
}
