import 'package:equatable/equatable.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/attachment.dart';

/// One attachment of one email, as the user asked to save it.
class SaveToDriveTarget with EquatableMixin {
  final Session session;
  final AccountId accountId;
  final EmailId emailId;
  final Attachment attachment;

  const SaveToDriveTarget({
    required this.session,
    required this.accountId,
    required this.emailId,
    required this.attachment,
  });

  static String emailKeyOf(AccountId accountId, EmailId emailId) =>
      '${accountId.id.value}:${emailId.id.value}';

  String get emailKey => emailKeyOf(accountId, emailId);

  String get blobKey => '$emailKey/${attachment.blobId?.value}';

  @override
  List<Object?> get props => [session, accountId, emailId, attachment];
}
