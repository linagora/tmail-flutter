import 'package:core/core.dart';
import 'package:http_parser/http_parser.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_body_part.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_body_value.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header_value.dart';
import 'package:jmap_dart_client/jmap/mail/email/individual_header_identifier.dart';
import 'package:jmap_dart_client/jmap/mail/email/keyword_identifier.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/email/email_action_type.dart';
import 'package:model/email/mail_priority_header.dart';
import 'package:model/extensions/email_address_extension.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_request.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/identity_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/create_email_request.dart';
import 'package:tmail_ui_user/features/email/domain/extensions/list_attachments_extension.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/mailbox/domain/model/create_new_mailbox_request.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_cache.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_persistent_cache.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/extensions/sending_email_extension.dart';
import 'package:tmail_ui_user/features/sending_queue/presentation/model/sending_email_arguments.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';

extension CreateEmailRequestExtension on CreateEmailRequest {

  Set<EmailAddress> createSenders() {
    if (identity?.email?.isNotEmpty == true) {
      return { identity!.toEmailAddress() };
    } else if (ownEmailAddress.isNotEmpty) {
      return { EmailAddress(null, ownEmailAddress) };
    } else {
      return {};
    }
  }

  String createMdnEmailAddress() {
    if (emailActionType == EmailActionType.editDraft && fromSender?.isNotEmpty == true) {
      return fromSender!.first.emailAddress;
    } else if (ownEmailAddress.isNotEmpty) {
      return ownEmailAddress;
    } else {
      return '';
    }
  }

  Set<EmailAddress>? createReplyToRecipients({bool isNotReplyTo = false}) {
    if (replyToRecipients?.isNotEmpty == true) {
      return replyToRecipients;
    }

    if (isNotReplyTo || isRestrictedDistributionRequired) return null;

    if (identity?.replyTo?.isNotEmpty == true) {
      return identity!.replyTo!.map((address) {
        if (address.name?.isNotEmpty == true) return address;
        return EmailAddress(identity!.name, address.email);
      }).toSet();
    }

    if (identity != null) {
      return identity!.email?.isNotEmpty == true
        ? {EmailAddress(identity!.name, identity!.email)}
        : null;
    }

    return ownEmailAddress.isNotEmpty
      ? {EmailAddress(null, ownEmailAddress)}
      : null;
  }


  Set<EmailBodyPart> createAttachments() => attachments?.toEmailBodyPart() ?? {};

  Map<KeyWordIdentifier, bool>? createKeywords() {
    final markers = {
      ..._mailboxKeywords(),
      if (isRestrictedDistribution) RestrictedDistribution.keywordIdentifier: true,
    };
    if (markers.isEmpty && keywords == null) return null;

    return {
      ...markers,
      for (final keyword in keywords ?? const <KeyWordIdentifier>[]) keyword: true,
    };
  }

  Map<KeyWordIdentifier, bool> _mailboxKeywords() {
    if (draftsMailboxId != null) {
      return {KeyWordIdentifier.emailDraft: true, KeyWordIdentifier.emailSeen: true};
    }
    if (templateMailboxId != null) return {KeyWordIdentifier.emailSeen: true};
    return {};
  }

  Map<MailboxId, bool>? createMailboxIds() {
    if (draftsMailboxId != null
      || outboxMailboxId != null
      || templateMailboxId != null
    ) {
      return {
        if (draftsMailboxId != null)
          draftsMailboxId!: true,
        if (outboxMailboxId != null)
          outboxMailboxId!: true,
        if (templateMailboxId != null)
          templateMailboxId!: true,
      };
    } else {
      return null;
    }
  }

  MessageIdsHeaderValue? createInReplyTo() {
    if (_keepsReplyThreading) {
      return messageId;
    }
    return null;
  }

  // A restored reply uses a restore action type but still needs its headers.
  bool get _keepsReplyThreading => const {
    EmailActionType.reply,
    EmailActionType.replyToList,
    EmailActionType.replyAll,
    EmailActionType.reopenComposerBrowser,
    EmailActionType.restoreComposerFromPersistentCache,
  }.contains(emailActionType);

  MessageIdsHeaderValue? createReferences() {
    if (_keepsReplyThreading || emailActionType == EmailActionType.forward) {
      Set<String> ids = {};
      if (messageId?.ids.isNotEmpty == true) {
        ids.addAll(messageId!.ids);
      }
      if (references?.ids.isNotEmpty == true) {
        ids.addAll(references!.ids);
      }
      if (ids.isNotEmpty) {
        return MessageIdsHeaderValue(ids);
      }
    }
    return null;
  }

  Email generateEmail({
    required String newEmailContent,
    required Set<EmailBodyPart> newEmailAttachments,
    required String userAgent,
    required PartId partId,
    bool withIdentityHeader = false,
    bool isDraft = false,
    bool isTemplate = false,
  }) {
    return Email(
      mailboxIds: createMailboxIds(),
      from: createSenders(),
      sender: isTemplate ? null : sender,
      to: toRecipients,
      cc: ccRecipients,
      bcc: bccRecipients,
      replyTo: createReplyToRecipients(isNotReplyTo: isDraft || isTemplate),
      inReplyTo: createInReplyTo(),
      references: createReferences(),
      keywords: createKeywords(),
      subject: subject,
      htmlBody: {
        EmailBodyPart(
          partId: partId,
          type: MediaType.parse(Constant.textHtmlMimeType)
        )
      },
      bodyValues: {
        partId: EmailBodyValue(
          value: newEmailContent,
          isEncodingProblem: false,
          isTruncated: false,
          individualHeaders: {
            IndividualHeaderIdentifier.acceptLanguageHeader: TextHeaderValue(
              LocalizationService.supportedLocalesToLanguageTags(),
            ),
            IndividualHeaderIdentifier.contentLanguageHeader: TextHeaderValue(
              LocalizationService.getInitialLocale().toLanguageTag(),
            ),
          },
        )
      },
      attachments: newEmailAttachments.isNotEmpty
        ? newEmailAttachments
        : null,
      individualHeaders: {
        IndividualHeaderIdentifier.headerUserAgent: TextHeaderValue(userAgent),
        if (hasRequestReadReceipt) ...{
          IndividualHeaderIdentifier.headerMdn: TextHeaderValue(createMdnEmailAddress()),
          IndividualHeaderIdentifier.headerReturnPath: TextHeaderValue(createMdnEmailAddress()),
        },
        if (withIdentityHeader)
          IndividualHeaderIdentifier.identityHeader: TextHeaderValue(identity?.id?.id.value),
        if (isMarkAsImportant) ...{
          IndividualHeaderIdentifier.xPriorityHeader: const TextHeaderValue(MailPriorityHeader.firstXPriority),
          IndividualHeaderIdentifier.importanceHeader: const TextHeaderValue(MailPriorityHeader.highImportance),
          IndividualHeaderIdentifier.priorityHeader: const TextHeaderValue(MailPriorityHeader.urgentPriority),
        },
        if (isRestrictedDistribution)
          RestrictedDistribution.header: const TextHeaderValue(RestrictedDistribution.headerValue),
        if (isDraft && _draftAnswering != null)
          EmailAnswering.header: TextHeaderValue(_draftAnswering!.headerValue),
      },
    );
  }

  // A locked email can have lost what it answers, and must still reopen locked.
  EmailAnswering? get _draftAnswering =>
      answering ?? (isRestrictedDistributionRequired ? EmailAnswering.unknown : null);

  EmailRequest createEmailRequest({required Email emailObject}) {
    if (emailActionType == EmailActionType.editSendingEmail) {
      return emailSendingQueue!.toEmailRequest(newEmail: emailObject);
    } else {
      return EmailRequest(
        email: emailObject,
        sentMailboxId: sentMailboxId,
        identityId: identity?.id,
        emailIdDestroyed: draftsEmailId,
        emailIdAnsweredOrForwarded: answerForwardEmailId,
        emailActionType: emailActionType,
        previousEmailId: unsubscribeEmailId,
        answering: _draftAnswering,
      );
    }
  }

  CreateNewMailboxRequest? createMailboxRequest() {
    if (outboxMailboxId == null) {
      return CreateNewMailboxRequest(MailboxName(PresentationMailbox.outboxRole.inCaps));
    } else {
      return null;
    }
  }

  SendingEmailArguments toSendingEmailArguments({required Email emailObject}) {
    return SendingEmailArguments(
      session,
      accountId,
      createEmailRequest(emailObject: emailObject),
      createMailboxRequest()
    );
  }

  ComposerCache generateComposerCache({
    required Email emailCreated,
    bool isPersistent = false,
  }) {
    if (isPersistent) {
      return ComposerPersistentCache(
        email: emailCreated,
        hasRequestReadReceipt: hasRequestReadReceipt,
        isMarkAsImportant: isMarkAsImportant,
        isSendingAnonymously: isSendingAnonymously,
        actionType: EmailActionType.restoreComposerFromPersistentCache,
        draftEmailId: draftsEmailId,
        composerId: composerId,
        isCleanClose: false,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
      );
    }
    return ComposerCache(
      email: emailCreated,
      hasRequestReadReceipt: hasRequestReadReceipt,
      isMarkAsImportant: isMarkAsImportant,
      isSendingAnonymously: isSendingAnonymously,
      displayMode: displayMode,
      composerIndex: composerIndex,
      composerId: composerId,
      draftHash: savedDraftHash,
      actionType: savedActionType,
      draftEmailId: draftsEmailId,
      templateEmailId: templateEmailId,
    );
  }
}