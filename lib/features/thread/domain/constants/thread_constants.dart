import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/core/unsigned_int.dart';
import 'package:jmap_dart_client/jmap/mail/email/individual_header_identifier.dart';
import 'package:model/email/email_property.dart';
import 'package:model/extensions/email_list_header_extension.dart';

class ThreadConstants {
  static const maxCountEmails = 20;
  static final defaultLimit = UnsignedInt(maxCountEmails);
  static final propertiesDefault = Properties({
    EmailProperty.id,
    EmailProperty.blobId,
    EmailProperty.subject,
    EmailProperty.from,
    EmailProperty.to,
    EmailProperty.cc,
    EmailProperty.bcc,
    EmailProperty.keywords,
    EmailProperty.size,
    EmailProperty.receivedAt,
    EmailProperty.sentAt,
    EmailProperty.preview,
    EmailProperty.hasAttachment,
    EmailProperty.replyTo,
    EmailProperty.mailboxIds,
    EmailProperty.threadId,
    IndividualHeaderIdentifier.xPriorityHeader.value,
    IndividualHeaderIdentifier.importanceHeader.value,
    IndividualHeaderIdentifier.priorityHeader.value,
    ListHeaderIdentifier.listUnsubscribe.value,
  });
  static final propertiesUpdatedDefault = propertiesDefault;

  static final propertiesGetEmailContent = Properties({
    EmailProperty.sender,
    EmailProperty.bodyValues,
    EmailProperty.htmlBody,
    EmailProperty.attachments,
    EmailProperty.headers,
    EmailProperty.keywords,
    EmailProperty.mailboxIds,
    EmailProperty.messageId,
    EmailProperty.references,
    IndividualHeaderIdentifier.sMimeStatusHeader.value,
  });

  static final propertiesGetDetailedEmail = Properties({
    EmailProperty.id,
    EmailProperty.sender,
    EmailProperty.blobId,
    EmailProperty.subject,
    EmailProperty.from,
    EmailProperty.to,
    EmailProperty.cc,
    EmailProperty.bcc,
    EmailProperty.keywords,
    EmailProperty.size,
    EmailProperty.receivedAt,
    EmailProperty.sentAt,
    EmailProperty.preview,
    EmailProperty.hasAttachment,
    EmailProperty.replyTo,
    EmailProperty.mailboxIds,
    EmailProperty.threadId,
    EmailProperty.bodyValues,
    EmailProperty.htmlBody,
    EmailProperty.attachments,
    EmailProperty.headers,
    IndividualHeaderIdentifier.sMimeStatusHeader.value,
    IndividualHeaderIdentifier.identityHeader.value,
  });

  static final propertiesCalendarEvent = Properties({
    ...propertiesDefault.value,
    IndividualHeaderIdentifier.headerCalendarEvent.value,
  });

  static final propertiesThreadDetailAdditional = Properties({
    ListHeaderIdentifier.listPost.value,
    EmailProperty.references,
    EmailProperty.messageId,
  });

  static const int defaultMaxHeightEmailItemOnBrowser = 40;

  static final propertiesParseEmailByBlobId = Properties({
    EmailProperty.id,
    EmailProperty.blobId,
    EmailProperty.subject,
    EmailProperty.from,
    EmailProperty.to,
    EmailProperty.cc,
    EmailProperty.bcc,
    EmailProperty.keywords,
    EmailProperty.size,
    EmailProperty.receivedAt,
    EmailProperty.sentAt,
    EmailProperty.preview,
    EmailProperty.hasAttachment,
    EmailProperty.replyTo,
    EmailProperty.mailboxIds,
    EmailProperty.bodyValues,
    EmailProperty.htmlBody,
    EmailProperty.attachments,
    EmailProperty.headers,
    EmailProperty.messageId,
    EmailProperty.references,
  });

  static final propertiesComposerEmailFetch = Properties({
    EmailProperty.id,
    EmailProperty.blobId,
    EmailProperty.threadId,
    EmailProperty.htmlBody,
    EmailProperty.attachments,
  });
}
