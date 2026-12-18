import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:flutter/material.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_header.dart';
import 'package:model/email/email_action_type.dart';
import 'package:model/email/email_property.dart';
import 'package:model/email/presentation_email.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/composer_action_type.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/model/sending_email.dart';
import 'package:tmail_ui_user/features/thread/domain/state/get_email_by_id_state.dart';
import 'package:tmail_ui_user/features/thread/domain/usecases/get_email_by_id_interactor.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

extension RestrictedDistributionComposerExtension on ComposerController {
  ComposerRestrictedDistributionSource get _restrictedDistributionSource =>
      Get.find<ComposerRestrictedDistributionSource>();

  bool get isRestrictedDistribution => _restrictedDistributionSource.isRestrictedOf(composerId);

  /// On when answering a restricted email: the option cannot be turned off and no recipient can be added.
  bool get isRestrictedDistributionRequired => _restrictedDistributionSource.isRequiredOf(composerId);

  /// Null when the composer does not offer the option.
  bool? get restrictedDistributionOption => RestrictedDistribution.composerOption(
        status: _restrictedDistributionSource.accountStatus,
        isRestricted: isRestrictedDistribution,
      );

  /// The actions of the phone More menu, the option only while it is offered,
  /// and no template of an answer of a restricted email.
  List<ComposerActionType> get composerMoreActionTypes {
    final isOffered = restrictedDistributionOption != null;
    final isRequired = isRestrictedDistributionRequired;
    return ComposerActionType.values
        .where((actionType) => isOffered || actionType != ComposerActionType.restrictedDistribution)
        .where((actionType) => !isRequired || actionType != ComposerActionType.saveAsTemplate)
        .toList();
  }

  /// While required, only tells why the option stays on.
  void toggleRestrictedDistribution(BuildContext context) {
    // The option shows why it is locked, so a tap on it says nothing more.
    if (isRestrictedDistributionRequired) return;

    final appLocalizations = AppLocalizations.of(context);
    _restrictedDistributionSource.toggle(composerId);
    appToast.showToastSuccessMessage(
      context,
      isRestrictedDistribution
          ? appLocalizations.restrictedDistributionIsEnabled
          : appLocalizations.restrictedDistributionIsDisabled,
    );
  }

  /// A reopened email keeps its restriction, read from its own keywords, and an
  /// answer of a restricted email gets it for good.
  void setupRestrictedDistribution(ComposerArguments arguments) {
    _restrictedDistributionSource.loadAccountStatus();
    answering = _answeringOf(arguments);
    final keywords = switch (currentEmailActionType) {
      EmailActionType.editDraft ||
      EmailActionType.editAsNewEmail ||
      EmailActionType.reopenComposerBrowser ||
      EmailActionType.restoreComposerFromPersistentCache =>
        arguments.presentationEmail?.keywords,
      EmailActionType.editSendingEmail =>
        arguments.sendingEmail?.email.keywords,
      _ => null,
    };
    _restrictedDistributionSource.setRestricted(
      composerId,
      RestrictedDistribution.hasRestrictedKeyword(keywords),
    );
    // The account dropping the restriction is not an edit of the author.
    _restrictedDistributionSource.listenRestrictionDropped(
      composerId,
      () => applyComposerDefault(() {}, wasRestrictedDistribution: true),
    );
    if (!_answersEmailOf(arguments)) return;
    _restrictedDistributionSource.setRequired(composerId, true);
    // A draft is released once its content is loaded, an answer never.
    if (_isReleasedFromArguments) {
      unawaited(releaseRestrictedDistributionOfDraft(
        hasInReplyTo: arguments.messageId?.ids.isNotEmpty == true ||
            EmailAnswering.hasInReplyTo(arguments.sendingEmail?.email),
      ));
    }
  }

  bool get _isReleasedFromArguments => const {
        EmailActionType.reopenComposerBrowser,
        EmailActionType.restoreComposerFromPersistentCache,
        EmailActionType.editSendingEmail,
      }.contains(currentEmailActionType);

  EmailAnswering? _answeringOf(ComposerArguments arguments) => switch (arguments.emailActionType) {
        EmailActionType.reopenComposerBrowser ||
        EmailActionType.restoreComposerFromPersistentCache =>
          arguments.answering,
        EmailActionType.editSendingEmail => _answeringOfSendingEmail(arguments.sendingEmail),
        final actionType => EmailAnswering.ofAction(actionType, arguments.presentationEmail?.id),
      };

  EmailAnswering? _answeringOfSendingEmail(SendingEmail? sendingEmail) => sendingEmail == null
      ? null
      : sendingEmail.answering ??
          EmailAnswering.ofAction(sendingEmail.emailActionType, sendingEmail.emailIdAnsweredOrForwarded);

  /// Fails closed: a restricted draft is locked until [releaseRestrictedDistributionOfDraft]
  /// finds that it answers no restricted email.
  bool _answersEmailOf(ComposerArguments arguments) => switch (currentEmailActionType) {
        EmailActionType.reply ||
        EmailActionType.replyAll ||
        EmailActionType.replyToList =>
          RestrictedDistribution.isRestrictedEmail(
            arguments.presentationEmail?.keywords,
            _restrictedDistributionSource.accountStatus,
          ),
        EmailActionType.editDraft ||
        EmailActionType.reopenComposerBrowser ||
        EmailActionType.restoreComposerFromPersistentCache =>
          isRestrictedDistribution,
        EmailActionType.editSendingEmail => isRestrictedDistribution &&
            arguments.sendingEmail?.emailActionType != EmailActionType.forward,
        _ => false,
      };

  /// Reads the answered email again, the source of truth, so that a reply turned
  /// restricted by hand stays free. Without `X-Twake-Answering`, `In-Reply-To` alone locks.
  Future<void> releaseRestrictedDistributionOfDraft({required bool hasInReplyTo}) async {
    if (!isRestrictedDistributionRequired) return;
    final answered = answering;
    final isRequired = switch (answered) {
      null => hasInReplyTo,
      // A forward is never locked, whatever email it carries.
      _ when answered.keyword == EmailAnswering.forwardedKeyword => false,
      _ => await _isRestrictedEmailOnServer(answered.emailId),
    };
    if (isRequired || isClosed) return;
    _restrictedDistributionSource.setRequired(composerId, false);
  }

  Future<bool> _isRestrictedEmailOnServer(EmailId emailId) async {
    final answeredEmail = await _readEmail(emailId, Properties({EmailProperty.keywords}));
    return answeredEmail == null || RestrictedDistribution.hasRestrictedKeyword(answeredEmail.keywords);
  }

  /// Null when [emailId] cannot be read, so that every caller fails closed.
  Future<PresentationEmail?> _readEmail(EmailId emailId, Properties properties, {bool skipCache = false}) async {
    final session = mailboxDashBoardController.sessionCurrent;
    final accountId = composerAccountId;
    if (session == null || accountId == null) return null;
    try {
      final state = await Get.find<GetEmailByIdInteractor>()
          .execute(session, accountId, emailId, properties: properties, skipCache: skipCache)
          .last;
      return state.fold<PresentationEmail?>((_) => null, (success) => success is GetEmailByIdSuccess ? success.email : null);
    } catch (e) {
      logWarning('RestrictedDistributionComposerExtension::_readEmail: $e');
      return null;
    }
  }

  /// Takes what a reopened draft answers from its content. A cached draft can come
  /// without its headers, which proves nothing, so they are read from the server.
  void setupAnsweringOfDraft(Email? draft) {
    if (currentEmailActionType != EmailActionType.editDraft) return;
    if (_hasAnsweringHeaders(draft)) {
      _applyAnsweringOfDraft(draft!);
    } else {
      unawaited(resolveAnsweringOfDraft());
    }
  }

  /// Reads what a locked draft answers from the server while it is unknown, so that
  /// a save keeps it instead of writing the unknown email.
  Future<void> resolveAnsweringOfDraft() async {
    final draftId = _draftIdWithUnknownAnswering;
    if (draftId == null) return;
    final draft = await _readEmail(draftId, Properties({EmailProperty.headers}), skipCache: true);
    final headers = draft?.emailHeader ?? const <EmailHeader>[];
    if (headers.isEmpty || !_isAnsweringStillUnknown) return;
    _applyAnsweringOfDraft(Email(headers: headers.toSet()));
  }

  /// Null unless this is a locked draft that does not know yet what it answers.
  EmailId? get _draftIdWithUnknownAnswering {
    if (currentEmailActionType != EmailActionType.editDraft || !_isLockedWithUnknownAnswering) return null;
    return composerArguments.value?.presentationEmail?.id;
  }

  bool get _isLockedWithUnknownAnswering => isRestrictedDistributionRequired && _isAnsweringStillUnknown;

  bool get _isAnsweringStillUnknown => answering == null && !isClosed;

  bool _hasAnsweringHeaders(Email? draft) =>
      draft?.headers?.isNotEmpty == true || EmailAnswering.fromEmail(draft) != null;

  void _applyAnsweringOfDraft(Email draft) {
    answering = EmailAnswering.fromEmail(draft);
    unawaited(releaseRestrictedDistributionOfDraft(hasInReplyTo: EmailAnswering.hasInReplyTo(draft)));
  }

  void disposeRestrictedDistribution() => _restrictedDistributionSource.clear(composerId);
}
