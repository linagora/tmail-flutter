import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/save_to_drive_target.dart';
import 'package:tmail_ui_user/features/save_to_drive/domain/model/saved_to_drive_keyword.dart';

/// The eligible attachments of one shown email, as a LOOKUP asks about them.
class DriveLookupTarget {
  final Session session;
  final AccountId accountId;
  final EmailId emailId;
  final List<Id> blobIds;

  /// Keywords of the email as shown; null when not known.
  final Map<KeyWordIdentifier, bool>? keywords;

  const DriveLookupTarget({
    required this.session,
    required this.accountId,
    required this.emailId,
    required this.blobIds,
    this.keywords,
  });

  String get emailKey => SaveToDriveTarget.emailKeyOf(accountId, emailId);

  bool get hasKeyword => keywords?[savedToDriveKeyword] == true;
}
