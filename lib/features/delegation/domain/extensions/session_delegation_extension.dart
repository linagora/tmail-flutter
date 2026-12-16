import 'package:delegation/utils/delegation_constants.dart';
import 'package:jmap_dart_client/jmap/account_id.dart';
import 'package:jmap_dart_client/jmap/core/account/account.dart';
import 'package:jmap_dart_client/jmap/core/capability/capability_identifier.dart';
import 'package:jmap_dart_client/jmap/core/capability/default_capability.dart';
import 'package:jmap_dart_client/jmap/core/session/session.dart';
import 'package:model/extensions/session_extension.dart';

extension SessionDelegationExtension on Session {
  /// An owner mailbox I can open: `isPersonal: false` with `jmap:mail`.
  bool isDelegatedAccount(AccountId accountId) {
    final account = accounts[accountId];
    return account != null && _isOpenableDelegatedAccount(account);
  }

  /// [accountId] while this session still lists it as delegated, otherwise my own account.
  AccountId delegatedAccountIdOrMine(AccountId? accountId) =>
      accountId != null && isDelegatedAccount(accountId) ? accountId : this.accountId;

  bool get supportsDelegation => capabilities.containsKey(DelegationConstants.delegationCapability);

  /// The owner can let a delegate send only on their behalf. Without it every delegate sends as the owner.
  bool get supportsDelegateSendAs {
    final capability = capabilities[DelegationConstants.delegationCapability];
    return capability is DefaultCapability &&
        capability.properties?[DelegationConstants.sendAsSupportedProperty] == true;
  }

  /// The owner of [accountId] may have limited me to sending on their behalf.
  bool mayLimitSendAs(AccountId accountId) => supportsDelegateSendAs && isDelegatedAccount(accountId);

  /// The signed-in user's address, the only `Sender` the server accepts. Empty when the session names none:
  /// a username that is not an address would only make the server refuse the `Sender`.
  String get writerEmailAddress => getOwnEmailAddressOrEmpty();

  /// A delegated mailbox sends in its owner's name, so its composer always shows From.
  bool composerAlwaysShowsFrom(AccountId accountId) => isDelegatedAccount(accountId);

  /// Owner mailboxes on this session that [isDelegatedAccount] accepts.
  Iterable<MapEntry<AccountId, Account>> get delegatedAccounts =>
      accounts.entries.where((entry) => _isOpenableDelegatedAccount(entry.value));

  bool get hasDelegatedAccounts => delegatedAccounts.isNotEmpty;

  static bool _isOpenableDelegatedAccount(Account account) =>
      account.isPersonal == false &&
      account.accountCapabilities.containsKey(CapabilityIdentifier.jmapMail);
}
