import 'package:equatable/equatable.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox_rights.dart';
import 'package:model/email/attachment.dart';

/// One attachment of one email, as the user asked to save it.
class SaveToDriveTarget with EquatableMixin {
  final Session session;
  final AccountId accountId;
  final EmailId emailId;
  final Attachment attachment;

  /// Keywords and rights of the email as shown; null when not known.
  final Map<KeyWordIdentifier, bool>? keywords;
  final MailboxRights? mailboxRights;

  const SaveToDriveTarget({
    required this.session,
    required this.accountId,
    required this.emailId,
    required this.attachment,
    this.keywords,
    this.mailboxRights,
  });

  static String emailKeyOf(AccountId accountId, EmailId emailId) =>
      '${accountId.id.value}:${emailId.id.value}';

  String get emailKey => emailKeyOf(accountId, emailId);

  String get blobKey => '$emailKey/${attachment.blobId?.value}';

  @override
  List<Object?> get props => [session, accountId, emailId, attachment, keywords, mailboxRights];
}
