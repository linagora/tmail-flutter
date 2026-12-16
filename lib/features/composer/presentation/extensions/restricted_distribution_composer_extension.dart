import 'dart:async';

import 'package:core/utils/app_logger.dart';
import 'package:flutter/material.dart';
import 'package:jmap_dart_client/jmap/core/properties/properties.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:model/email/email_action_type.dart';
import 'package:model/email/email_property.dart';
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
    if (_isReleasedFromArguments(arguments)) {
      unawaited(releaseRestrictedDistributionOfDraft(
        hasInReplyTo: arguments.messageId?.ids.isNotEmpty == true,
      ));
    }
  }

  bool _isReleasedFromArguments(ComposerArguments arguments) => switch (currentEmailActionType) {
        EmailActionType.reopenComposerBrowser ||
        EmailActionType.restoreComposerFromPersistentCache =>
          true,
        EmailActionType.editSendingEmail =>
          !_actionsLosingTheAnswer.contains(arguments.sendingEmail?.emailActionType),
        _ => false,
      };

  // A queue entry of these actions does not name the email it answers, so it stays locked.
  static const _actionsLosingTheAnswer = {
    EmailActionType.editDraft,
    EmailActionType.reopenComposerBrowser,
    EmailActionType.restoreComposerFromPersistentCache,
    EmailActionType.editSendingEmail,
  };

  EmailAnswering? _answeringOf(ComposerArguments arguments) => switch (arguments.emailActionType) {
        EmailActionType.reopenComposerBrowser ||
        EmailActionType.restoreComposerFromPersistentCache =>
          arguments.answering,
        EmailActionType.editSendingEmail => _answeringOfSendingEmail(arguments.sendingEmail),
        final actionType => EmailAnswering.ofAction(actionType, arguments.presentationEmail?.id),
      };

  EmailAnswering? _answeringOfSendingEmail(SendingEmail? sendingEmail) => sendingEmail == null
      ? null
      : EmailAnswering.ofAction(sendingEmail.emailActionType, sendingEmail.emailIdAnsweredOrForwarded);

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
    final session = mailboxDashBoardController.sessionCurrent;
    final accountId = composerAccountId;
    if (session == null || accountId == null) return true;
    try {
      final state = await Get.find<GetEmailByIdInteractor>()
          .execute(session, accountId, emailId, properties: Properties({EmailProperty.keywords}))
          .last;
      final answeredEmail = state.fold((_) => null, (success) => success is GetEmailByIdSuccess ? success.email : null);
      return answeredEmail == null || RestrictedDistribution.hasRestrictedKeyword(answeredEmail.keywords);
    } catch (e) {
      logWarning('RestrictedDistributionComposerExtension::_isRestrictedEmailOnServer: $e');
      return true;
    }
  }

  void disposeRestrictedDistribution() => _restrictedDistributionSource.clear(composerId);
}
