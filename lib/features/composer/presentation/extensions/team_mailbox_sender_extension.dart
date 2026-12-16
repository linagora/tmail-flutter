import 'package:get/get.dart';
import 'package:jmap_dart_client/jmap/mail/email/email.dart';
import 'package:jmap_dart_client/jmap/identities/identity.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/extensions/email_extension.dart';
import 'package:model/extensions/list_presentation_mailbox_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/composer_controller.dart';
import 'package:tmail_ui_user/features/composer/presentation/model/prefix_recipient_state.dart';
import 'package:tmail_ui_user/features/composer/presentation/utils/writer_address.dart';
import 'package:tmail_ui_user/features/delegation/domain/extensions/session_delegation_extension.dart';

extension TeamMailboxSenderExtension on ComposerController {

  // shortcut: mapMailboxById is not reactive, so a composer opened before the mailboxes load shows the team rows on its next rebuild, read a Riverpod mailbox provider once one exists.
  bool get isTeamIdentitySelected => isTeamIdentity(identitySelected.value);

  bool isTeamIdentity(Identity? identity) =>
      mailboxDashBoardController.mapMailboxById.values.isTeamMailboxAddress(identity?.email);

  bool get isFromAlwaysShown {
    final accountId = composerAccountId;
    return accountId != null && (mailboxDashBoardController.sessionCurrent?.composerAlwaysShowsFrom(accountId) ?? false);
  }

  bool get isSentByShown => isTeamIdentitySelected && !isSendingAnonymously.value;

  // A team identity or a delegated mailbox sends in someone else's name, so the user must see who sends.
  PrefixRecipientState get fromRowState => isTeamIdentitySelected || isFromAlwaysShown
      ? PrefixRecipientState.enabled
      : fromRecipientState.value;

  /// The signed-in user, the only `Sender` the server accepts, even in a delegated view.
  EmailAddress? get writerAddress {
    final address = mailboxDashBoardController.sessionCurrent?.writerEmailAddress ?? '';
    if (address.isEmpty) return null;
    return writerAddressFor(address, listFromIdentities);
  }

  Set<EmailAddress>? get teamMailboxSender => teamMailboxSenderFor(identitySelected.value);

  Set<EmailAddress>? teamMailboxSenderFor(Identity? identity) {
    if (!isTeamIdentity(identity) || isSendingAnonymously.value) return null;
    final writer = writerAddress;
    return writer == null ? null : {writer};
  }

  // An own-identity email has no Sender either, so only a team From shows it was sent anonymously.
  // The content request does not fetch From, so the caller passes the From it already knows.
  bool isSentAnonymouslyFromTeam(Email? email, {Set<EmailAddress>? knownFrom}) {
    if (email == null || !email.hasNoSender) return false;
    final mailboxes = mailboxDashBoardController.mapMailboxById.values;
    final from = email.from ?? knownFrom;
    // Before the mailboxes load the From cannot be checked, so keep the writer hidden.
    return mailboxes.isEmpty || mailboxes.isTeamMailboxAddress(from?.firstOrNull?.email);
  }

  bool? get sendAnonymouslyToCache =>
      hasChosenSendAnonymously || isSendingAnonymouslyByDefault != null
          ? isSendingAnonymously.value
          : null;

  static const _anonymityDefaultWait = Duration(seconds: 10);

  // A team send waits for the anonymous default, so it never carries the Sender the default removes.
  // A read that never ends counts as failed: the send goes out as the toggle shows.
  Future<void> waitForTeamAnonymityDefault() async {
    if (!isTeamIdentitySelected || hasChosenSendAnonymously || isSendingAnonymouslyByDefault != null) return;
    await anonymityDefaultLoading?.timeout(_anonymityDefaultWait, onTimeout: () {});
  }

  void toggleSendAnonymously() {
    hasChosenSendAnonymously = true;
    hasUserChosenSendAnonymously = true;
    isSendingAnonymously.toggle();
  }

  void restoreSendAnonymously(bool isAnonymous) {
    hasChosenSendAnonymously = true;
    isSendingAnonymously.value = isAnonymous;
  }
}
