import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';

import '../models/provisioning_server_label.dart';
import '../utils/backend_reset_client.dart';
import '../utils/jmap/jmap_email_flags_updater.dart';

/// Restricted distribution state on the server, set behind the app's back.
class RestrictedDistributionProvisioner {
  const RestrictedDistributionProvisioner();

  static const labelDisplayName = 'Restricted distribution';

  /// Creates the dr label read-only and red, as an administrator provisions it. The app reads it once per account, so call it before the app mounts.
  Future<void> enableFor(String user) => BackendResetClient.createLabel(
        ProvisioningServerLabel(
          user: user,
          keyword: RestrictedDistribution.keyword,
          displayName: labelDisplayName,
          color: '#e53935',
          readOnly: true,
        ),
      );

  /// Adds the dr keyword to the Inbox emails with these exact subjects.
  Future<void> restrictEmails(List<String> subjects) => JmapEmailFlagsUpdater().update(
        subjects: subjects,
        keyword: KeyWordIdentifier(RestrictedDistribution.keyword),
      );
}
