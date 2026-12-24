import 'dart:async';

import 'package:flutter/material.dart';
import 'package:model/email/email_action_type.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/composer/domain/model/email_answering.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/draft_answering_composer_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/composer_action_type.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/features/sending_queue/domain/model/sending_email.dart';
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

  /// Does nothing while required: the option itself shows why it is locked.
  void toggleRestrictedDistribution(BuildContext context) {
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

  void disposeRestrictedDistribution() => _restrictedDistributionSource.clear(composerId);
}
