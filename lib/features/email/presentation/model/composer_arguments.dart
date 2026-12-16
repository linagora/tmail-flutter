import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:jmap_dart_client/jmap/mail/mailbox/mailbox.dart';
import 'package:model/model.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/screen_display_mode.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_cache.dart';
import 'package:tmail_ui_user/features/mailbox_dashboard/data/model/composer_persistent_cache.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/model/sending_email.dart';
import 'package:tmail_ui_user/features/email/domain/extensions/email_attachment_classifier_extension.dart';
import 'package:tmail_ui_user/features/sending_queue/presentation/model/sending_email_action_type.dart';
import 'package:tmail_ui_user/main/routes/router_arguments.dart';

class ComposerArguments extends RouterArguments {
  final EmailActionType emailActionType;
  final PresentationEmail? presentationEmail;
  final String? emailContents;
  final List<SharedMediaFile>? listSharedMediaFile;
  final List<EmailAddress>? listEmailAddress;
  final List<Attachment>? attachments;
  final Role? mailboxRole;
  final SendingEmail? sendingEmail;
  final String? subject;
  final String? body;
  final MessageIdsHeaderValue? messageId;
  final MessageIdsHeaderValue? references;
  final EmailId? previousEmailId;
  final IdentityId? selectedIdentityId;
  final List<Attachment>? inlineImages;
  final bool? hasRequestReadReceipt;
  final bool? isMarkAsImportant;
  final bool? isSendingAnonymously;
  final ScreenDisplayMode displayMode;
  final List<EmailAddress>? cc;
  final List<EmailAddress>? bcc;
  final String? listPost;
  final String? composerId;
  final int? savedDraftHash;
  final EmailActionType? savedActionType;
  final EmailId? savedEmailDraftId;
  final EmailId? savedEmailTemplateId;
  final MailboxId? savedDraftMailboxId;
  /// The account a restored draft was saved in, `null` composes in the shown account.
  final AccountId? accountId;
  /// The email a restored composer answers, read from its `X-Twake-Answering` header.
  final EmailAnswering? answering;

  ComposerArguments({
    this.emailActionType = EmailActionType.compose,
    this.presentationEmail,
    this.emailContents,
    this.attachments,
    this.mailboxRole,
    this.listEmailAddress,
    this.listSharedMediaFile,
    this.sendingEmail,
    this.subject,
    this.body,
    this.messageId,
    this.references,
    this.previousEmailId,
    this.selectedIdentityId,
    this.inlineImages,
    this.hasRequestReadReceipt,
    this.displayMode = ScreenDisplayMode.normal,
    this.cc,
    this.bcc,
    this.listPost,
    this.isMarkAsImportant,
    this.isSendingAnonymously,
    this.composerId,
    this.savedDraftHash,
    this.savedActionType,
    this.savedEmailDraftId,
    this.savedEmailTemplateId,
    this.savedDraftMailboxId,
    this.accountId,
    this.answering,
  });

  factory ComposerArguments.fromSendingEmail(SendingEmail sendingEmail) =>
    ComposerArguments(
      emailActionType: EmailActionType.editSendingEmail,
      sendingEmail: sendingEmail
    );

  factory ComposerArguments.fromContentShared(
    String content, {
    List<SharedMediaFile>? filesShared,
  }) =>
    ComposerArguments(
      emailActionType: EmailActionType.composeFromContentShared,
      emailContents: content,
      listSharedMediaFile: filesShared,
    );

  factory ComposerArguments.fromFileShared(List<SharedMediaFile> filesShared) =>
    ComposerArguments(
      emailActionType: EmailActionType.composeFromFileShared,
      listSharedMediaFile: filesShared
    );

  factory ComposerArguments.fromEmailAddress(EmailAddress emailAddress) =>
    ComposerArguments(
      emailActionType: EmailActionType.composeFromEmailAddress,
      listEmailAddress: [emailAddress]
    );

  factory ComposerArguments.fromMailtoUri({
    List<EmailAddress>? listEmailAddress,
    String? subject,
    String? body,
    List<EmailAddress>? cc,
    List<EmailAddress>? bcc
  }) => ComposerArguments(
    emailActionType: EmailActionType.composeFromMailtoUri,
    listEmailAddress: listEmailAddress,
    subject: subject,
    body: body,
    cc: cc,
    bcc: bcc,
  );

  factory ComposerArguments.editDraftEmail({
    required PresentationEmail presentationEmail,
    required MailboxId savedDraftMailboxId,
  }) => ComposerArguments(
      emailActionType: EmailActionType.editDraft,
      presentationEmail: presentationEmail,
      savedDraftMailboxId: savedDraftMailboxId,
    );
  
  factory ComposerArguments.editAsNewEmail(
    PresentationEmail presentationEmail, {
    EmailId? savedEmailTemplateId
  }) => ComposerArguments(
    emailActionType: EmailActionType.editAsNewEmail,
    presentationEmail: presentationEmail,
    savedEmailTemplateId: savedEmailTemplateId,
  );

  factory ComposerArguments.fromSessionStorageBrowser(ComposerCache composerCache) {
    final classified = composerCache.email?.toPresentationAttachments();
    return ComposerArguments(
      emailActionType: EmailActionType.reopenComposerBrowser,
      presentationEmail: composerCache.email?.toPresentationEmail(),
      emailContents: composerCache.email?.emailContentList.asHtmlString,
      attachments: classified?.attachments,
      selectedIdentityId: composerCache.email?.identityIdFromHeader,
      inlineImages: classified?.inlineImages,
      messageId: composerCache.email?.inReplyTo,
      answering: EmailAnswering.fromEmail(composerCache.email),
      references: composerCache.email?.references,
      hasRequestReadReceipt: composerCache.hasRequestReadReceipt,
      displayMode: composerCache.displayMode,
      isMarkAsImportant: composerCache.isMarkAsImportant,
      isSendingAnonymously: composerCache.isSendingAnonymously,
      composerId: composerCache.composerId,
      savedDraftHash: composerCache.draftHash,
      savedActionType: composerCache.actionType,
      savedEmailDraftId: composerCache.draftEmailId,
      savedEmailTemplateId: composerCache.templateEmailId,
      savedDraftMailboxId: composerCache.actionType == EmailActionType.editDraft
          ? composerCache.email?.mailboxIds?.keys.firstOrNull
          : null,
    );
  }

  factory ComposerArguments.replyEmail({
    required PresentationEmail presentationEmail,
    required String? content,
    required List<Attachment>? inlineImages,
    Role? mailboxRole,
    MessageIdsHeaderValue? messageId,
    MessageIdsHeaderValue? references,
    String? listPost,
  }) => ComposerArguments(
    emailActionType: EmailActionType.reply,
    presentationEmail: presentationEmail,
    emailContents: content,
    inlineImages: inlineImages,
    mailboxRole: mailboxRole,
    messageId: messageId,
    references: references,
    listPost: listPost,
  );

  factory ComposerArguments.replyToListEmail({
    required PresentationEmail presentationEmail,
    required String? content,
    required List<Attachment>? inlineImages,
    Role? mailboxRole,
    MessageIdsHeaderValue? messageId,
    MessageIdsHeaderValue? references,
    String? listPost,
  }) => ComposerArguments(
    emailActionType: EmailActionType.replyToList,
    presentationEmail: presentationEmail,
    emailContents: content,
    inlineImages: inlineImages,
    mailboxRole: mailboxRole,
    messageId: messageId,
    references: references,
    listPost: listPost,
  );

  factory ComposerArguments.replyAllEmail({
    required PresentationEmail presentationEmail,
    required String? content,
    required List<Attachment>? inlineImages,
    Role? mailboxRole,
    MessageIdsHeaderValue? messageId,
    MessageIdsHeaderValue? references,
    String? listPost,
  }) => ComposerArguments(
    emailActionType: EmailActionType.replyAll,
    presentationEmail: presentationEmail,
    emailContents: content,
    inlineImages: inlineImages,
    mailboxRole: mailboxRole,
    messageId: messageId,
    references: references,
    listPost: listPost,
  );

  factory ComposerArguments.forwardEmail({
    required PresentationEmail presentationEmail,
    required String? content,
    required List<Attachment>? attachments,
    required List<Attachment>? inlineImages,
    MessageIdsHeaderValue? messageId,
    MessageIdsHeaderValue? references,
  }) => ComposerArguments(
    emailActionType: EmailActionType.forward,
    presentationEmail: presentationEmail,
    emailContents: content,
    attachments: attachments,
    inlineImages: inlineImages,
    mailboxRole: presentationEmail.mailboxContain?.role,
    messageId: messageId,
    references: references,
  );

  SendingEmailActionType get sendingEmailActionType => sendingEmail != null
    ? SendingEmailActionType.edit
    : SendingEmailActionType.create;

  factory ComposerArguments.fromComposerPersistentCache(
    ComposerPersistentCache cache, {
    AccountId? accountId,
  }) {
    final classified = cache.email?.toPresentationAttachments();
    return ComposerArguments(
      emailActionType: EmailActionType.restoreComposerFromPersistentCache,
      presentationEmail: cache.email?.toPresentationEmail(),
      messageId: cache.email?.inReplyTo,
      answering: EmailAnswering.fromEmail(cache.email),
      references: cache.email?.references,
      emailContents: cache.email?.emailContentList.asHtmlString,
      attachments: classified?.attachments,
      selectedIdentityId: cache.email?.identityIdFromHeader,
      inlineImages: classified?.inlineImages,
      hasRequestReadReceipt: cache.hasRequestReadReceipt,
      isMarkAsImportant: cache.isMarkAsImportant,
      isSendingAnonymously: cache.isSendingAnonymously,
      composerId: cache.composerId,
      displayMode: cache.displayMode,
      savedDraftHash: cache.draftHash,
      savedActionType: cache.actionType,
      savedEmailDraftId: cache.draftEmailId,
      savedEmailTemplateId: cache.templateEmailId,
      accountId: accountId,
    );
  }

  factory ComposerArguments.fromUnsubscribeMailtoLink({
    List<EmailAddress>? listEmailAddress,
    String? subject,
    String? body,
    EmailId? previousEmailId
  }) =>
    ComposerArguments(
      emailActionType: EmailActionType.composeFromUnsubscribeMailtoLink,
      listEmailAddress: listEmailAddress,
      subject: subject,
      body: body,
      previousEmailId: previousEmailId,
    );


  @override
  List<Object?> get props => [
    emailActionType,
    presentationEmail,
    emailContents,
    attachments,
    mailboxRole,
    listEmailAddress,
    listSharedMediaFile,
    sendingEmail,
    subject,
    body,
    messageId,
    references,
    previousEmailId,
    selectedIdentityId,
    inlineImages,
    hasRequestReadReceipt,
    isMarkAsImportant,
    isSendingAnonymously,
    displayMode,
    cc,
    bcc,
    listPost,
    composerId,
    savedDraftHash,
    savedActionType,
    savedEmailDraftId,
    sendingEmailActionType,
    savedDraftMailboxId,
    accountId,
    answering,
  ];

  ComposerArguments copyWith({
    EmailActionType? emailActionType,
    PresentationEmail? presentationEmail,
    String? emailContents,
    List<SharedMediaFile>? listSharedMediaFile,
    List<EmailAddress>? listEmailAddress,
    List<Attachment>? attachments,
    Role? mailboxRole,
    SendingEmail? sendingEmail,
    String? subject,
    String? body,
    MessageIdsHeaderValue? messageId,
    MessageIdsHeaderValue? references,
    EmailId? previousEmailId,
    IdentityId? selectedIdentityId,
    List<Attachment>? inlineImages,
    bool? hasRequestReadReceipt,
    bool? isMarkAsImportant,
    bool? isSendingAnonymously,
    ScreenDisplayMode? displayMode,
    List<EmailAddress>? cc,
    List<EmailAddress>? bcc,
    String? listPost,
    String? composerId,
    int? savedDraftHash,
    EmailActionType? savedActionType,
    EmailId? savedEmailDraftId,
    EmailId? savedEmailTemplateId,
    MailboxId? savedDraftMailboxId,
    AccountId? accountId,
    EmailAnswering? answering,
  }) {
    return ComposerArguments(
      emailActionType: emailActionType ?? this.emailActionType,
      presentationEmail: presentationEmail ?? this.presentationEmail,
      emailContents: emailContents ?? this.emailContents,
      listSharedMediaFile: listSharedMediaFile ?? this.listSharedMediaFile,
      listEmailAddress: listEmailAddress ?? this.listEmailAddress,
      attachments: attachments ?? this.attachments,
      mailboxRole: mailboxRole ?? this.mailboxRole,
      sendingEmail: sendingEmail ?? this.sendingEmail,
      subject: subject ?? this.subject,
      body: body ?? this.body,
      messageId: messageId ?? this.messageId,
      references: references ?? this.references,
      previousEmailId: previousEmailId ?? this.previousEmailId,
      selectedIdentityId: selectedIdentityId ?? this.selectedIdentityId,
      inlineImages: inlineImages ?? this.inlineImages,
      hasRequestReadReceipt: hasRequestReadReceipt ?? this.hasRequestReadReceipt,
      isMarkAsImportant: isMarkAsImportant ?? this.isMarkAsImportant,
      isSendingAnonymously: isSendingAnonymously ?? this.isSendingAnonymously,
      displayMode: displayMode ?? this.displayMode,
      cc: cc ?? this.cc,
      bcc: bcc ?? this.bcc,
      listPost: listPost ?? this.listPost,
      composerId: composerId ?? this.composerId,
      savedDraftHash: savedDraftHash ?? this.savedDraftHash,
      savedActionType: savedActionType ?? this.savedActionType,
      savedEmailDraftId: savedEmailDraftId ?? this.savedEmailDraftId,
      savedEmailTemplateId: savedEmailTemplateId ?? this.savedEmailTemplateId,
      savedDraftMailboxId: savedDraftMailboxId ?? this.savedDraftMailboxId,
      accountId: accountId ?? this.accountId,
      answering: answering ?? this.answering,
    );
  }
}
