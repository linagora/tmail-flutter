import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:jmap_dart_client/jmap/mail/email/email_address.dart';
import 'package:model/extensions/email_address_extension.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tmail_ui_user/features/base/handle_urgent_exception.dart';
import 'package:tmail_ui_user/features/base/interactor_consumer.dart';
import 'package:tmail_ui_user/features/delegation/domain/model/add_delegates_result.dart';
import 'package:tmail_ui_user/features/delegation/domain/state/add_delegates_state.dart';
import 'package:tmail_ui_user/features/delegation/presentation/model/add_delegates_form.dart';
import 'package:tmail_ui_user/features/delegation/presentation/providers/delegate_providers.dart';
import 'package:tmail_ui_user/features/email/presentation/utils/email_utils.dart';

part 'add_delegates_notifier.g.dart';

/// The add delegates dialog: pick addresses, then one `Delegate/set`. See ADR-0115.
@riverpod
class AddDelegatesNotifier extends _$AddDelegatesNotifier with InteractorConsumer {
  @override
  AddDelegatesForm build() => const AddDelegatesForm();

  /// Adds [emailAddress] as a chip, or returns why it is refused.
  DelegateAddressRefusal? pick(
    EmailAddress emailAddress, {
    required String ownUsername,
    required Set<String> delegateUsernames,
    required Set<String> teamMailboxEmails,
  }) {
    final address = emailAddress.emailAddress.trim();
    final refusal = _refusalOf(address.toLowerCase(), ownUsername.toLowerCase(), delegateUsernames, teamMailboxEmails);
    if (refusal != null) {
      state = state.copyWith(refusal: (reason: refusal, address: address));
      return refusal;
    }
    final candidate = DelegateCandidate(EmailAddress(emailAddress.name, address));
    state = state.copyWith(candidates: [...state.candidates, candidate], clearRefusal: true);
    return null;
  }

  DelegateAddressRefusal? _refusalOf(
    String username,
    String ownUsername,
    Set<String> delegateUsernames,
    Set<String> teamMailboxEmails,
  ) {
    // The request already holds its chips, so a chip picked now would never be sent.
    if (state.isSubmitting) return DelegateAddressRefusal.submitting;
    if (!isWellFormedDelegateAddress(username)) return DelegateAddressRefusal.invalid;
    // A username-only owner has no domain to compare, so the server decides.
    final ownDomain = EmailUtils.getDomainByEmailAddress(ownUsername);
    if (ownDomain.isNotEmpty && EmailUtils.getDomainByEmailAddress(username) != ownDomain) {
      return DelegateAddressRefusal.otherDomain;
    }
    if (_containsIgnoreCase(teamMailboxEmails, username)) return DelegateAddressRefusal.teamMailbox;
    if (username == ownUsername) return DelegateAddressRefusal.yourself;
    if (_containsIgnoreCase(delegateUsernames, username)) return DelegateAddressRefusal.alreadyDelegate;
    if (state.candidates.any((candidate) => candidate.username.toLowerCase() == username)) {
      return DelegateAddressRefusal.alreadyPicked;
    }
    return null;
  }

  bool _containsIgnoreCase(Set<String> addresses, String username) =>
      addresses.any((address) => address.toLowerCase() == username);

  /// Drops chips picked before the team mailbox list loaded that turn out to be team mailboxes.
  void refuseTeamMailboxes(Set<String> teamMailboxEmails) {
    // The request already holds its chips, so the server refuses them instead.
    if (state.isSubmitting) return;
    _refuseTypedTeamMailbox(teamMailboxEmails);
    final kept = state.candidates
        .where((candidate) => !_containsIgnoreCase(teamMailboxEmails, candidate.username.toLowerCase()))
        .toList();
    if (kept.length == state.candidates.length) return;
    state = state.copyWith(candidates: kept, hasDroppedTeamMailboxes: true);
  }

  void _refuseTypedTeamMailbox(Set<String> teamMailboxEmails) {
    final typedAddress = state.pendingAddress.trim();
    if (!_containsIgnoreCase(teamMailboxEmails, typedAddress.toLowerCase())) return;
    state = state.copyWith(refusal: (reason: DelegateAddressRefusal.teamMailbox, address: typedAddress));
  }

  void _refuseLoadedTeamMailboxes(Session session) {
    final teamMailboxEmails = ref.read(teamMailboxEmailsProvider(session)).value;
    if (teamMailboxEmails != null) refuseTeamMailboxes(teamMailboxEmails);
  }

  void unpick(DelegateCandidate candidate) {
    if (state.isSubmitting) return;
    state = state.copyWith(candidates: state.candidates.where((item) => item != candidate).toList());
  }

  void setSendAs(bool sendAs) {
    if (!state.isSubmitting) state = state.copyWith(sendAs: sendAs);
  }

  /// Says why a typed address is refused as soon as it is a whole address, so Add never offers it.
  void typeAddress(
    String text, {
    required String ownUsername,
    required Set<String> delegateUsernames,
    required Set<String> teamMailboxEmails,
  }) {
    if (text == state.pendingAddress) return;
    final address = text.trim();
    final refusal = _refusalWhileTyping(address.toLowerCase(), ownUsername.toLowerCase(), delegateUsernames, teamMailboxEmails);
    final typed = state.copyWith(pendingAddress: text, clearRefusal: true);
    state = refusal == null ? typed : typed.copyWith(refusal: (reason: refusal, address: address));
  }

  DelegateAddressRefusal? _refusalWhileTyping(
    String username,
    String ownUsername,
    Set<String> delegateUsernames,
    Set<String> teamMailboxEmails,
  ) {
    final refusal = _refusalOf(username, ownUsername, delegateUsernames, teamMailboxEmails);
    return switch (refusal) {
      // Text still being typed is not an address yet, so it is only refused on Add.
      DelegateAddressRefusal.invalid || DelegateAddressRefusal.submitting => null,
      DelegateAddressRefusal.otherDomain when _isOwnDomainPrefix(username, ownUsername) =>
        DelegateAddressRefusal.unfinishedOwnDomain,
      _ => refusal,
    };
  }

  bool _isOwnDomainPrefix(String username, String ownUsername) =>
      EmailUtils.getDomainByEmailAddress(ownUsername).startsWith(EmailUtils.getDomainByEmailAddress(username));

  bool get _hasChipsToSend => state.candidates.isNotEmpty && state.canAdd;

  /// Sends one `Delegate/set` for every chip.
  Future<AddDelegatesSubmission> submit(Session session) async {
    if (state.isSubmitting || !_hasChipsToSend) return const AddDelegatesIgnored();
    final usernames = state.candidates.map((candidate) => candidate.username).toSet();
    final sendAs = state.sendAs;
    final interactor = ref.read(addDelegatesInteractorProvider);
    state = state.copyWith(isSubmitting: true, clearRefusal: true);

    AddDelegatesResult? result;
    var wasRoutedAsUrgent = false;
    await consumeInteractor(InteractorConsumeRequest(
      run: () => interactor.execute(session, usernames, sendAs: sendAs).last,
      // The dialog cannot close while this runs, and a created delegate must reach the caller anyway.
      isStale: () => false,
      onSuccess: (success) {
        if (success is AddDelegatesSuccess) result = success.result;
      },
      onFailure: (error, _) => wasRoutedAsUrgent = isUrgentException(error),
    ));
    final added = result;
    if (ref.mounted) {
      state = _formAfter(added);
      // A list loaded during the request was skipped, so the chips kept for a retry are re-checked now.
      if (added == null) _refuseLoadedTeamMailboxes(session);
    }
    return added == null
        ? AddDelegatesFailed(wasRoutedAsUrgent: wasRoutedAsUrgent)
        : AddDelegatesSucceeded(added);
  }

  AddDelegatesForm _formAfter(AddDelegatesResult? result) {
    if (result == null) return state.copyWith(isSubmitting: false);
    final rejected = state.candidates
        .where((candidate) => result.rejectedUsernames.containsKey(candidate.username))
        .map((candidate) => DelegateCandidate(candidate.emailAddress, isRejected: true))
        .toList();
    // Nothing rejected closes the dialog, so the chips stay while it fades out.
    if (rejected.isEmpty) return state.copyWith(isSubmitting: false);
    return AddDelegatesForm(candidates: rejected, sendAs: state.sendAs);
  }
}
