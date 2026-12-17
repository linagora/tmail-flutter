import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/extensions/session_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/team_mailbox_sender_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/manager/delegated_send_mode_tracker.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/delegated_send_mode.dart';
import 'package:tmail_ui_user/features/composer/presentation/providers/delegated_send_mode_provider.dart' show sendOnBehalfChoiceOf;
import 'package:tmail_ui_user/features/delegation/domain/extensions/session_delegation_extension.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/active_account.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations.dart';

extension DelegateSenderExtension on ComposerController {
  ActiveAccount? get sendRightMailbox => delegatedSendRight?.mailbox;

  /// The last send mode of [sendRightMailbox], null outside a delegated mailbox.
  DelegatedSendMode? get delegatedSendMode => delegatedSendRight?.mode;

  bool get isSendingOnBehalf => delegatedSendMode?.isSendingOnBehalf ?? false;

  bool get canChooseSendOnBehalf => delegatedSendMode?.canChooseSendOnBehalf ?? false;

  bool get isSendOnBehalfChosen => delegatedSendMode?.isOnBehalfChosen ?? false;

  /// The `Sender` of the message: me, when I write for a team or on behalf of the owner.
  Set<EmailAddress>? get composerSender => composerSenderFor(identitySelected.value);

  /// A reopened draft reads its anonymity from a missing Sender, so an anonymous team draft keeps none, even on behalf.
  Set<EmailAddress>? get draftSender => isTeamIdentitySelected && isSendingAnonymously.value ? null : composerSender;

  /// [mode] is the one a widget watches, else the last one handed to this composer.
  Set<EmailAddress>? composerSenderFor(Identity? identity, {DelegatedSendMode? mode}) {
    final sendMode = mode ?? delegatedSendMode;
    if (sendMode != null && sendMode.isSendingOnBehalf) {
      // No address of mine is known: send no Sender and let the server refuse it, never a made-up one.
      return sendMode.writer.email?.isNotEmpty == true ? {sendMode.writer} : null;
    }
    return teamMailboxSenderFor(identity);
  }

  /// Anonymity only hides a team member, and on behalf I am the Sender anyway, so it has nothing to hide then.
  /// While the owner's rule loads, Send may still fall back to on-behalf, as the Sent by row shows.
  bool canSendAnonymouslyFor(DelegatedSendMode? mode) => isTeamIdentitySelected && mode?.shown.isSendingOnBehalf != true;

  /// Locked unless I picked sending on behalf myself, as a team or the owner sets the line otherwise.
  bool isSentByLockedFor(DelegatedSendMode? mode) => isSentByShown || mode?.isOnBehalfPickedByMe != true;

  /// On behalf, I am the Sender whatever the identity, so there is nothing to hide.
  VoidCallback? sentByHideActionFor(DelegatedSendMode? mode) =>
      isSentByShown && mode?.isSendingOnBehalf != true ? toggleSendAnonymously : null;

  /// Names the delegated mailbox whose owner's rule this composer follows, when the server offers the choice.
  /// [draftAccountId] is the account of a restored draft, which [composerAccountId] knows only after the first frame.
  void setupDelegateSendRight([AccountId? draftAccountId]) {
    final session = mailboxDashBoardController.sessionCurrent;
    final accountId = draftAccountId ?? composerAccountId;
    if (session == null || accountId == null) return;
    if (!session.mayLimitSendAs(accountId)) return;
    // My name for `Sender`: the owner's identities fill the From picker of a delegated mailbox.
    unawaited(accountIdentities.load(session, session.accountId).last);
    delegatedSendRight = DelegatedSendModeTracker(ActiveAccount.delegated(session, accountId));
  }

  void applyDelegatedSendMode(DelegatedSendMode mode) {
    if (isClosed) return;
    delegatedSendRight?.apply(mode);
  }

  Future<void> waitForDelegateSendRight() async => delegatedSendRight?.waitForRead();

  /// Both reads at once, so Send waits for the slower one only, never for the two timeouts in a row.
  Future<void> waitForSendRules() => Future.wait([waitForTeamAnonymityDefault(), waitForDelegateSendRight()]);

  /// Kept for my next messages from this mailbox, in every composer.
  void toggleSendOnBehalf(BuildContext context) {
    final mailbox = sendRightMailbox;
    if (!canChooseSendOnBehalf || mailbox == null) return;
    final isOnBehalf = !isSendOnBehalfChosen;
    unawaited(ProviderScope.containerOf(context, listen: false)
        .read(sendOnBehalfChoiceOf(mailbox).notifier)
        .toggle());

    final l10n = AppLocalizations.of(context);
    appToast.showToastSuccessMessage(
      context,
      isOnBehalf ? l10n.sendOnBehalfEnabled : l10n.sendOnBehalfDisabled,
    );
  }
}
