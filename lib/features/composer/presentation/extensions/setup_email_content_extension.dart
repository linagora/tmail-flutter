import 'dart:async';

import 'package:core/presentation/utils/html_transformer/transform_configuration.dart';
import 'package:core/utils/platform_info.dart';
import 'package:core/utils/string_convert.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/mail/email/individual_header_identifier.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/attachment.dart';
import 'package:model/email/email_action_type.dart';
import 'package:model/extensions/email_extension.dart';
import 'package:model/extensions/list_attachment_extension.dart';
import 'package:model/extensions/list_email_content_extension.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';
import 'package:tmail_ui_user/features/composer/domain/state/restore_email_inline_images_state.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/restricted_distribution_composer_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/team_mailbox_sender_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/setup_email_request_read_receipt_flag_for_edit_draft_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/setup_selected_identity_extension.dart';
import 'package:tmail_ui_user/features/email/domain/exceptions/email_exceptions.dart';
import 'package:tmail_ui_user/features/email/domain/state/get_email_content_state.dart';
import 'package:tmail_ui_user/features/email/domain/state/transform_html_email_content_state.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/download/domain/exceptions/download_attachment_exceptions.dart';
import 'package:tmail_ui_user/features/home/data/exceptions/session_exceptions.dart';
import 'package:tmail_ui_user/main/exceptions/logic_exception.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/main/routes/route_navigation.dart';

extension SetupEmailContentExtension on ComposerController {

  Future<void> setupEmailContent(ComposerArguments arguments) async {
    if (_isEditDraftContentAction) {
      await _getEmailContent(
        arguments,
        transformConfiguration: _loadsSenderContent(arguments)
            ? TransformConfiguration.forEditAsNewEmail()
            : TransformConfiguration.forEditDraftsEmail(),
        additionalProperties: Properties({
          IndividualHeaderIdentifier.identityHeader.value,
          EmailAnswering.header.value,
        }),
      );
    } else if (currentEmailActionType == EmailActionType.editSendingEmail) {
      _loadSendingEmailContent(arguments);
    } else if (currentEmailActionType == EmailActionType.composeFromContentShared) {
      _loadSimpleEmailContent(_plainTextToEditorHtml(arguments.emailContents));
    } else if (_isMailtoContentAction) {
      _loadSimpleEmailContent(_plainTextToEditorHtml(arguments.body));
    } else if (_isReplyForwardContentAction) {
      await _loadReplyForwardEmailContent(arguments);
    } else if (currentEmailActionType == EmailActionType.reopenComposerBrowser) {
      await _loadReopenBrowserEmailContent(arguments);
    } else if (currentEmailActionType == EmailActionType.restoreComposerFromPersistentCache) {
      await _loadMobileRestoredEmailContent(arguments);
    } else {
      emailContentsViewState.value = Right(LoadEmailContentCompleted());
    }
  }

  /// "Edit as new" of a received email loads the sender's HTML. A saved
  /// template opens through the same action but is the user's own content.
  bool _loadsSenderContent(ComposerArguments arguments) =>
      currentEmailActionType == EmailActionType.editAsNewEmail &&
      arguments.savedEmailTemplateId == null;

  bool get _isEditDraftContentAction => const {
    EmailActionType.editAsNewEmail,
    EmailActionType.editDraft,
  }.contains(currentEmailActionType);

  bool get _isMailtoContentAction => const {
    EmailActionType.composeFromMailtoUri,
    EmailActionType.composeFromUnsubscribeMailtoLink,
  }.contains(currentEmailActionType);

  bool get _isReplyForwardContentAction => const {
    EmailActionType.reply,
    EmailActionType.replyToList,
    EmailActionType.replyAll,
    EmailActionType.forward,
  }.contains(currentEmailActionType);

  void _loadSendingEmailContent(ComposerArguments arguments) {
    final sendingEmail = arguments.sendingEmail;
    final htmlContent = sendingEmail?.presentationEmail.emailContentList.asHtmlString ?? '';
    final successState = GetEmailContentSuccess(
      htmlEmailContent: htmlContent,
      emailCurrent: sendingEmail?.email,
    );
    if (PlatformInfo.isWeb) setTextEditorWeb(htmlContent);
    emailContentsViewState.value = Right(successState);
  }

  /// Mailto `body` (RFC 6068) and text shared from another app are plain
  /// text coming from untrusted sources (links in received emails,
  /// List-Unsubscribe headers, arbitrary web pages). They must never be
  /// interpreted as markup by the editor.
  String _plainTextToEditorHtml(String? text) {
    if (text == null || text.isEmpty) return '';
    return StringConvert.convertTextContentToHtmlContent(text);
  }

  void _loadSimpleEmailContent(String content) {
    if (PlatformInfo.isWeb && content.isNotEmpty) setTextEditorWeb(content);
    emailContentsViewState.value = Right(GetEmailContentSuccess(htmlEmailContent: content));
  }

  Future<void> _loadReplyForwardEmailContent(ComposerArguments arguments) async {
    if (arguments.emailContents?.trim().isEmpty ?? true) {
      await _getEmailContent(
        arguments,
        transformConfiguration: TransformConfiguration.forReplyForwardEmptyEmail(),
      );
      return;
    }

    final resultState = await transformHtmlEmailContentInteractor.execute(
      arguments.emailContents ?? '',
      TransformConfiguration.forReplyForwardEmail(),
    ).last;

    final uiState = resultState.fold((f) => f, (s) => s);

    if (uiState is TransformHtmlEmailContentSuccess) {
      _applyTransformedReplyContent(uiState.htmlContent, arguments);
    } else if (uiState is TransformHtmlEmailContentFailure) {
      _setEmailContentFailure(GetEmailContentFailure(uiState.exception));
    } else {
      emailContentsViewState.value = Right(LoadEmailContentCompleted());
    }
  }

  void _applyTransformedReplyContent(String emailContent, ComposerArguments arguments) {
    _applyWebQuotingIfNeeded(emailContent, arguments);
    emailContentsViewState.value = Right(GetEmailContentSuccess(htmlEmailContent: emailContent));
  }

  void _applyWebQuotingIfNeeded(String emailContent, ComposerArguments arguments) {
    if (!PlatformInfo.isWeb) return;
    bool cannotApplyQuoting = currentContext == null ||
        arguments.presentationEmail == null ||
        currentEmailActionType == null;
    if (cannotApplyQuoting) {
      return;
    }
    final emailContentQuoted = getEmailContentQuotedAsHtml(
      locale: Localizations.localeOf(currentContext!),
      appLocalizations: AppLocalizations.of(currentContext!),
      emailContent: emailContent,
      emailActionType: currentEmailActionType!,
      presentationEmail: arguments.presentationEmail!,
    );
    setTextEditorWeb(emailContentQuoted);
  }

  Future<void> _loadReopenBrowserEmailContent(ComposerArguments arguments) async {
    final content = arguments.emailContents ?? '';
    final inlineImages = arguments.inlineImages ?? [];
    final displayMode = arguments.displayMode;

    if (content.trim().isEmpty) {
      emailContentsViewState.value = Left(GetEmailContentFailure(EmptyEmailContentException()));
      return;
    }

    final canSkipInlineRestoration = displayMode.isNotContentVisible() && inlineImages.isEmpty;
    if (canSkipInlineRestoration) {
      setTextEditorWeb(content);
      emailContentsViewState.value = Right(GetEmailContentSuccess(htmlEmailContent: content));
      return;
    }

    await _restoreInlineImages(content, inlineImages);
  }

  Future<void> _restoreInlineImages(String content, List<Attachment> inlineImages) async {
    final accountId = composerAccountId;
    final downloadUrl = mailboxDashBoardController.baseDownloadUrl;

    if (restoreEmailInlineImagesInteractor == null) {
      emailContentsViewState.value = Left(GetEmailContentFailure(const InteractorNotInitialized()));
      return;
    }

    if (accountId == null) {
      emailContentsViewState.value = Left(GetEmailContentFailure(NotFoundAccountIdException()));
      return;
    }

    if (downloadUrl.isEmpty) {
      emailContentsViewState.value = Left(GetEmailContentFailure(DownloadUrlIsNullException()));
      return;
    }

    final resultState = await restoreEmailInlineImagesInteractor!.execute(
      htmlContent: content,
      transformConfiguration: TransformConfiguration.forRestoreEmail(),
      mapUrlDownloadCID: inlineImages.toMapCidImageDownloadUrl(
        accountId: accountId,
        downloadUrl: downloadUrl,
      ),
    ).last;

    final uiState = resultState.fold((f) => f, (s) => s);

    if (uiState is RestoreEmailInlineImagesSuccess) {
      if (PlatformInfo.isWeb) {
        setTextEditorWeb(uiState.emailContent);
      }
      emailContentsViewState.value = Right(GetEmailContentSuccess(htmlEmailContent: uiState.emailContent));
    } else if (uiState is RestoreEmailInlineImagesFailure) {
      _setEmailContentFailure(GetEmailContentFailure(uiState.exception));
    } else {
      emailContentsViewState.value = Right(LoadEmailContentCompleted());
    }
  }

  void _setEmailContentFailure(GetEmailContentFailure failure) {
    emailContentsViewState.value = Left(failure);
    consumeState(Stream.value(Left(failure)));
  }

  Future<void> _loadMobileRestoredEmailContent(ComposerArguments arguments) async {
    final content = arguments.emailContents ?? '';
    final inlineImages = arguments.inlineImages ?? [];

    if (content.trim().isEmpty) {
      emailContentsViewState.value = Left(GetEmailContentFailure(EmptyEmailContentException()));
      return;
    }

    if (inlineImages.isEmpty) {
      emailContentsViewState.value = Right(GetEmailContentSuccess(htmlEmailContent: content));
      return;
    }

    await _restoreInlineImages(content, inlineImages);
  }

  Future<void> _getEmailContent(
    ComposerArguments arguments, {
    required TransformConfiguration transformConfiguration,
    Properties? additionalProperties,
  }) async {
    final session = mailboxDashBoardController.sessionCurrent;
    final accountId = composerAccountId;
    final emailId = arguments.presentationEmail?.id;

    if (session == null) {
      emailContentsViewState.value = Left(GetEmailContentFailure(NotFoundSessionException()));
      return;
    }

    if (accountId == null) {
      emailContentsViewState.value = Left(GetEmailContentFailure(NotFoundAccountIdException()));
      return;
    }

    if (emailId == null) {
      emailContentsViewState.value = Left(GetEmailContentFailure(NotFoundEmailException()));
      return;
    }

    final resultState = await getEmailContentInteractor.execute(
      session,
      accountId,
      emailId,
      mailboxDashBoardController.baseDownloadUrl,
      transformConfiguration,
      additionalProperties: additionalProperties,
    ).last;

    final uiState = resultState.fold((f) => f, (s) => s);
    final knownFrom = arguments.presentationEmail?.from;

    if (uiState is GetEmailContentSuccess) {
      _setupEmailContentState(
        attachments: uiState.attachments,
        inlineImages: uiState.inlineImages,
        hasRequestReadReceipt: uiState.emailCurrent?.hasRequestReadReceipt,
        isSendingAnonymously: isSentAnonymouslyFromTeam(uiState.emailCurrent, knownFrom: knownFrom),
        identityIdFromHeader: uiState.emailCurrent?.identityIdFromHeader,
      );
      emailContentsViewState.value = Right(uiState);
      _setupAnsweringOfDraft(uiState.emailCurrent);
    } else if (uiState is GetEmailContentFromCacheSuccess) {
      _setupEmailContentState(
        attachments: uiState.attachments,
        inlineImages: uiState.inlineImages,
        hasRequestReadReceipt: uiState.emailCurrent.hasRequestReadReceipt,
        isSendingAnonymously: isSentAnonymouslyFromTeam(uiState.emailCurrent, knownFrom: knownFrom),
        identityIdFromHeader: uiState.emailCurrent.identityIdFromHeader,
      );
      emailContentsViewState.value = Right(uiState);
      _setupAnsweringOfDraft(uiState.emailCurrent);
    } else if (uiState is GetEmailContentFailure) {
      _setEmailContentFailure(uiState);
    } else {
      emailContentsViewState.value = Right(LoadEmailContentCompleted());
    }
  }

  void _setupAnsweringOfDraft(Email? draft) {
    if (currentEmailActionType != EmailActionType.editDraft) return;
    answering = EmailAnswering.fromEmail(draft);
    // A cached draft can come without its headers, which proves nothing about what it answers.
    final hasHeaders = draft?.headers?.isNotEmpty == true;
    if (answering == null && !hasHeaders) return;
    unawaited(releaseRestrictedDistributionOfDraft(hasInReplyTo: EmailAnswering.hasInReplyTo(draft)));
  }

  void _setupEmailContentState({
    required List<Attachment>? attachments,
    required List<Attachment>? inlineImages,
    bool? hasRequestReadReceipt,
    bool isSendingAnonymously = false,
    IdentityId? identityIdFromHeader,
  }) {
    initAttachmentsAndInlineImages(
      attachments: attachments,
      inlineImages: inlineImages,
    );
    if (_isEditDraftContentAction) {
      if (hasRequestReadReceipt != null) {
        setupEmailRequestReadReceiptFlag(hasRequestReadReceipt);
      }
      // A choice the user made while the draft loaded wins over the draft's value.
      if (currentEmailActionType == EmailActionType.editDraft && !hasUserChosenSendAnonymously) {
        restoreSendAnonymously(isSendingAnonymously);
      }
      setupSelectedIdentityForEditDraft(identityIdFromHeader);
    }
  }
}
