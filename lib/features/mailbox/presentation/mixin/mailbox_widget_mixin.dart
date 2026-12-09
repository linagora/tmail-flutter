import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/utils/platform_info.dart';
import 'package:model/extensions/presentation_mailbox_extension.dart';
import 'package:model/mailbox/presentation_mailbox.dart';
import 'package:tmail_ui_user/features/base/model/popup_menu_item_action.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/context_item_mailbox_action.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/mailbox_actions.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/subaddressing_access.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';
import 'package:tmail_ui_user/features/mailbox/presentation/model/popup_menu_item_mailbox_action.dart';

mixin MailboxWidgetMixin {

  /// A filter is a rule of my own account: the folder views of a delegated account turn it off.
  bool get canCreateFilter => true;

  /// Recovery restores into my own account: the folder views of a delegated account turn it off.
  bool get canRecoverDeletedMessages => true;

  MailboxActions _mailboxActionForSpam(bool spamReportEnabled) {
    return spamReportEnabled
      ? MailboxActions.disableSpamReport
      : MailboxActions.enableSpamReport;
  }

  List<MailboxActions> _listActionForDefaultMailbox(
    PresentationMailbox mailbox,
    bool spamReportEnabled,
    bool deletedMessageVaultSupported
  ) {
    if (mailbox.isVirtualFolder) {
      return [
        if (PlatformInfo.isWeb)
          MailboxActions.openInNewTab,
      ];
    }

    return [
      if (PlatformInfo.isWeb)
        MailboxActions.openInNewTab,
      if (!mailbox.isRecovered)
        MailboxActions.newSubfolder,
      MailboxActions.createFilter,
      if (mailbox.isTrash)
        ...[
          MailboxActions.moveFolderContent,
          MailboxActions.emptyTrash,
          if (deletedMessageVaultSupported && canRecoverDeletedMessages)
            MailboxActions.recoverDeletedMessages,
        ]
      else if (mailbox.isSpam)
        ...[
          MailboxActions.moveFolderContent,
          _mailboxActionForSpam(spamReportEnabled),
          MailboxActions.confirmMailSpam,
          MailboxActions.emptySpam
        ]
      else if (mailbox.countUnReadEmailsAsString.isNotEmpty)
        ...[
          MailboxActions.markAsRead,
          MailboxActions.moveFolderContent,
        ]
    ];
  }

  List<MailboxActions> _listSubaddressingAction(
    PresentationMailbox mailbox,
    SubaddressingAccess subaddressingAccess,
  ) {
    final isAllowed = mailbox.isSubaddressingAllowed;
    switch (subaddressingAccess) {
      case SubaddressingAccess.none:
        return [];
      case SubaddressingAccess.copyOnly:
        return [if (isAllowed) MailboxActions.copySubaddress];
      case SubaddressingAccess.disallowOnly:
        return [if (isAllowed) MailboxActions.disallowSubaddressing];
      case SubaddressingAccess.manage:
        return isAllowed
            ? [MailboxActions.disallowSubaddressing, MailboxActions.copySubaddress]
            : [MailboxActions.allowSubaddressing];
    }
  }

  List<MailboxActions> _listActionForPersonalMailbox(
    PresentationMailbox mailbox,
    SubaddressingAccess subaddressingAccess,
  ) {
    return [
      if (PlatformInfo.isWeb && mailbox.isSubscribedMailbox)
        MailboxActions.openInNewTab,
      MailboxActions.newSubfolder,
      MailboxActions.createFilter,
      if (mailbox.countUnReadEmailsAsString.isNotEmpty)
        MailboxActions.markAsRead,
      MailboxActions.move,
      MailboxActions.moveFolderContent,
      MailboxActions.rename,
      ..._listSubaddressingAction(mailbox, subaddressingAccess),
      if (mailbox.isSubscribedMailbox)
        MailboxActions.disableMailbox
      else
        MailboxActions.enableMailbox,
      MailboxActions.delete
    ];
  }

  List<MailboxActions> _listActionForTeamMailbox(
    PresentationMailbox mailbox,
    SubaddressingAccess subaddressingAccess,
  ) {
    return [
      if (PlatformInfo.isWeb &&
          mailbox.isSubscribedMailbox &&
          !mailbox.isTeamMailboxRoot)
        MailboxActions.openInNewTab,
      if (mailbox.myRights?.mayCreateChild == true)
        MailboxActions.newSubfolder,
      if (mailbox.countUnReadEmailsAsString.isNotEmpty)
        MailboxActions.markAsRead,
      if (mailbox.myRights?.mayRename == true)
        MailboxActions.rename,
      ..._listSubaddressingAction(mailbox, subaddressingAccess),
      if (mailbox.isTeamMailboxes)
        if (mailbox.isSubscribedMailbox)
          MailboxActions.disableMailbox
        else
          MailboxActions.enableMailbox,
      if (mailbox.isTrash && mailbox.myRights?.mayRemoveItems == true)
        MailboxActions.emptyTrash,
      if (mailbox.myRights?.mayDelete == true)
        MailboxActions.delete,
    ];
  }

  List<MailboxActions> _listActionForAllMailboxType(
    PresentationMailbox mailbox,
    bool spamReportEnabled,
    bool deletedMessageVaultSupported,
    SubaddressingAccess subaddressingAccess,
  ) {
    final actions = _listActionForMailboxType(
      mailbox,
      spamReportEnabled,
      deletedMessageVaultSupported,
      subaddressingAccess,
    );
    if (canCreateFilter) return actions;

    return actions.where((action) => action != MailboxActions.createFilter).toList();
  }

  List<MailboxActions> _listActionForMailboxType(
    PresentationMailbox mailbox,
    bool spamReportEnabled,
    bool deletedMessageVaultSupported,
    SubaddressingAccess subaddressingAccess,
  ) {
    if (mailbox.isDefault) {
      return _listActionForDefaultMailbox(
        mailbox,
        spamReportEnabled,
        deletedMessageVaultSupported,
      );
    } else if (mailbox.isPersonal) {
      return _listActionForPersonalMailbox(mailbox, subaddressingAccess);
    } else {
      return _listActionForTeamMailbox(mailbox, subaddressingAccess);
    }
  }

  List<ContextMenuItemMailboxAction> listContextMenuItemAction(
    PresentationMailbox mailbox,
    bool spamReportEnabled,
    bool deletedMessageVaultSupported,
    SubaddressingAccess subaddressingAccess,
    ImagePaths imagePaths,
    AppLocalizations appLocalizations,
  ) {
    final mailboxActionsSupported = _listActionForAllMailboxType(
      mailbox,
      spamReportEnabled,
      deletedMessageVaultSupported,
      subaddressingAccess,
    );

    final listContextMenuItemAction = mailboxActionsSupported
      .map((action) => ContextMenuItemMailboxAction(
        action,
        appLocalizations,
        imagePaths
      ))
      .toList();

    return listContextMenuItemAction;
  }

  List<PopupMenuItemAction> getListPopupMenuItemAction(
    AppLocalizations appLocalizations,
    ImagePaths imagePaths,
    PresentationMailbox presentationMailbox,
    bool spamReportEnabled,
    bool deletedMessageVaultSupported,
    SubaddressingAccess subaddressingAccess,
  ) {
    final mailboxActionsSupported = _listActionForAllMailboxType(
      presentationMailbox,
      spamReportEnabled,
      deletedMessageVaultSupported,
      subaddressingAccess,
    );

    final popupMenuActions = mailboxActionsSupported
      .map((action) => PopupMenuItemMailboxAction(
        action,
        appLocalizations,
        imagePaths,
      ))
      .toList();

    return popupMenuActions;
  }
}