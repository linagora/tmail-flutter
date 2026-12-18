import 'package:flutter/material.dart';
import 'package:model/email/email_action_type.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/composer/presentation/bridge/composer_restricted_distribution_source.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/composer_action_type.dart';
import 'package:tmail_ui_user/features/email/presentation/model/composer_arguments.dart';
import 'package:tmail_ui_user/features/labels/domain/model/restricted_distribution.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

extension RestrictedDistributionComposerExtension on ComposerController {
  ComposerRestrictedDistributionSource get _restrictedDistributionSource =>
      Get.find<ComposerRestrictedDistributionSource>();

  bool get isRestrictedDistribution => _restrictedDistributionSource.isRestrictedOf(composerId);

  /// Null when the composer does not offer the option.
  bool? get restrictedDistributionOption => RestrictedDistribution.composerOption(
        status: _restrictedDistributionSource.accountStatus,
        isRestricted: isRestrictedDistribution,
      );

  /// The actions of the phone More menu, the option only while it is offered.
  List<ComposerActionType> get composerMoreActionTypes {
    final isOffered = restrictedDistributionOption != null;
    return ComposerActionType.values
        .where((actionType) => isOffered || actionType != ComposerActionType.restrictedDistribution)
        .toList();
  }

  void toggleRestrictedDistribution(BuildContext context) {
    _restrictedDistributionSource.toggle(composerId);

    final appLocalizations = AppLocalizations.of(context);
    appToast.showToastSuccessMessage(
      context,
      isRestrictedDistribution
          ? appLocalizations.restrictedDistributionIsEnabled
          : appLocalizations.restrictedDistributionIsDisabled,
    );
  }

  /// A reopened email keeps its restriction, read from its own keywords.
  void setupRestrictedDistribution(ComposerArguments arguments) {
    _restrictedDistributionSource.loadAccountStatus();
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
  }

  void disposeRestrictedDistribution() => _restrictedDistributionSource.clear(composerId);
}
